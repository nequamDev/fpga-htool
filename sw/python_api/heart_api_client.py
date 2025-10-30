#!/usr/bin/env python3
"""
Heart Monitor API Client
Reads heart rate data from the FPGA via memory-mapped registers
and sends it to a remote API server via HTTP POST
"""

import argparse
import json
import time
import signal
import sys
from datetime import datetime
from typing import Dict, Optional
import mmap
import struct

try:
    import requests
except ImportError:
    print("Error: requests module not found. Install with: pip install requests")
    sys.exit(1)


class HeartMonitorDriver:
    """Driver for memory-mapped heart monitor hardware"""
    
    # Base address of the heart monitor peripheral
    BASE_ADDR = 0xA0000000
    
    # Register offsets
    REG_CTRL = 0x00
    REG_STATUS = 0x04
    REG_HR_DATA = 0x08
    REG_SPO2_DATA = 0x0C
    REG_FIFO_COUNT = 0x10
    REG_FIFO_DATA = 0x14
    REG_CONFIG = 0x18
    
    # Control bits
    CTRL_ENABLE = 0x01
    
    # Status bits
    STATUS_READY = 0x01
    STATUS_MASK = 0x06
    
    def __init__(self):
        self.mem_file = None
        self.mem_map = None
        
    def init(self):
        """Initialize the driver by mapping /dev/mem"""
        try:
            self.mem_file = open('/dev/mem', 'r+b')
            self.mem_map = mmap.mmap(
                self.mem_file.fileno(),
                length=4096,
                offset=self.BASE_ADDR,
                prot=mmap.PROT_READ | mmap.PROT_WRITE
            )
            print(f"Heart monitor driver initialized at 0x{self.BASE_ADDR:08X}")
            self.enable(True)
            return True
        except PermissionError:
            print("Error: Permission denied. Run with sudo.")
            return False
        except Exception as e:
            print(f"Error initializing driver: {e}")
            return False
    
    def close(self):
        """Close the driver"""
        if self.mem_map:
            self.enable(False)
            self.mem_map.close()
        if self.mem_file:
            self.mem_file.close()
        print("Heart monitor driver closed")
    
    def read_reg(self, offset: int) -> int:
        """Read a 32-bit register"""
        if not self.mem_map:
            return 0
        self.mem_map.seek(offset)
        value = struct.unpack('<I', self.mem_map.read(4))[0]
        return value
    
    def write_reg(self, offset: int, value: int):
        """Write a 32-bit register"""
        if not self.mem_map:
            return
        self.mem_map.seek(offset)
        self.mem_map.write(struct.pack('<I', value))
    
    def enable(self, enable: bool):
        """Enable or disable the heart monitor"""
        ctrl = self.read_reg(self.REG_CTRL)
        if enable:
            ctrl |= self.CTRL_ENABLE
        else:
            ctrl &= ~self.CTRL_ENABLE
        self.write_reg(self.REG_CTRL, ctrl)
        print(f"Heart monitor {'enabled' if enable else 'disabled'}")
    
    def is_ready(self) -> bool:
        """Check if sensor is ready"""
        status = self.read_reg(self.REG_STATUS)
        return (status & self.STATUS_READY) != 0
    
    def read_data(self) -> Dict:
        """Read heart rate and SpO2 data"""
        status = self.read_reg(self.REG_STATUS)
        hr = self.read_reg(self.REG_HR_DATA) & 0xFF
        spo2 = self.read_reg(self.REG_SPO2_DATA) & 0xFF
        fifo_count = self.read_reg(self.REG_FIFO_COUNT) & 0xFF
        
        status_code = (status & self.STATUS_MASK) >> 1
        status_str = {
            0: "normal",
            1: "finger_off",
            2: "calculating",
            3: "error"
        }.get(status_code, "unknown")
        
        return {
            'heart_rate': hr,
            'spo2': spo2,
            'status': status_str,
            'sensor_ready': (status & self.STATUS_READY) != 0,
            'fifo_count': fifo_count,
            'timestamp': datetime.utcnow().isoformat() + 'Z'
        }
    
    def set_sample_rate(self, rate: int):
        """Set sample rate (samples per second)"""
        self.write_reg(self.REG_CONFIG, rate)
        print(f"Sample rate set to {rate} sps")


class HeartMonitorAPIClient:
    """API client for sending heart monitor data to server"""
    
    def __init__(self, api_url: str, device_id: str = "ZU5UV_001"):
        self.api_url = api_url
        self.device_id = device_id
        self.driver = HeartMonitorDriver()
        self.running = False
        self.session = requests.Session()
        self.session.headers.update({
            'Content-Type': 'application/json',
            'User-Agent': 'HeartMonitor/1.0'
        })
        
    def init(self) -> bool:
        """Initialize the client"""
        return self.driver.init()
    
    def close(self):
        """Close the client"""
        self.driver.close()
        self.session.close()
    
    def send_data(self, data: Dict) -> bool:
        """Send heart rate data to API server"""
        # Add device ID to data
        payload = {
            'device_id': self.device_id,
            **data
        }
        
        try:
            response = self.session.post(
                self.api_url,
                json=payload,
                timeout=5
            )
            
            if response.status_code == 200 or response.status_code == 201:
                print(f"✓ Data sent: HR={data['heart_rate']} BPM, "
                      f"SpO2={data['spo2']}%, Status={data['status']}")
                return True
            else:
                print(f"✗ API error: {response.status_code} - {response.text}")
                return False
                
        except requests.exceptions.Timeout:
            print("✗ API request timeout")
            return False
        except requests.exceptions.ConnectionError:
            print("✗ API connection error")
            return False
        except Exception as e:
            print(f"✗ Error sending data: {e}")
            return False
    
    def run(self, interval: float = 5.0):
        """Main loop: read and send data periodically"""
        print(f"Starting heart monitor client (interval: {interval}s)")
        print(f"API endpoint: {self.api_url}")
        print(f"Device ID: {self.device_id}")
        print("\nWaiting for sensor to be ready...")
        
        # Wait for sensor to be ready
        timeout = 100
        while not self.driver.is_ready() and timeout > 0:
            time.sleep(0.1)
            timeout -= 1
        
        if not self.driver.is_ready():
            print("Error: Sensor not ready after timeout")
            return
        
        print("Sensor ready! Starting data transmission...\n")
        
        self.running = True
        try:
            while self.running:
                # Read data from sensor
                data = self.driver.read_data()
                
                # Only send if we have valid data (not calculating or error)
                if data['status'] in ['normal', 'good']:
                    self.send_data(data)
                else:
                    print(f"⚠ Sensor status: {data['status']}")
                
                # Wait for next interval
                time.sleep(interval)
                
        except KeyboardInterrupt:
            print("\n\nStopping...")
        finally:
            self.running = False


def signal_handler(sig, frame):
    """Handle Ctrl+C gracefully"""
    print("\n\nReceived interrupt signal, shutting down...")
    sys.exit(0)


def main():
    parser = argparse.ArgumentParser(
        description='Heart Monitor API Client',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  # Send data to API every 5 seconds
  python heart_api_client.py --api-url http://api.example.com/heartrate
  
  # Custom device ID and interval
  python heart_api_client.py --api-url http://api.example.com/heartrate \\
                             --device-id PATIENT_001 \\
                             --interval 10
  
  # Test mode (local echo server)
  python heart_api_client.py --api-url http://localhost:8000/test
        """
    )
    
    parser.add_argument(
        '--api-url',
        type=str,
        required=True,
        help='API endpoint URL for heart rate data'
    )
    
    parser.add_argument(
        '--device-id',
        type=str,
        default='ZU5UV_001',
        help='Device identifier (default: ZU5UV_001)'
    )
    
    parser.add_argument(
        '--interval',
        type=float,
        default=5.0,
        help='Data transmission interval in seconds (default: 5.0)'
    )
    
    parser.add_argument(
        '--sample-rate',
        type=int,
        default=100,
        help='Sensor sample rate in samples/sec (default: 100)'
    )
    
    parser.add_argument(
        '--test-mode',
        action='store_true',
        help='Test mode: print data without sending to API'
    )
    
    args = parser.parse_args()
    
    # Register signal handler
    signal.signal(signal.SIGINT, signal_handler)
    
    # Create and initialize client
    client = HeartMonitorAPIClient(args.api_url, args.device_id)
    
    if not client.init():
        print("Failed to initialize heart monitor driver")
        sys.exit(1)
    
    # Set sample rate if specified
    if args.sample_rate != 100:
        client.driver.set_sample_rate(args.sample_rate)
    
    try:
        if args.test_mode:
            # Test mode: just read and print
            print("Test mode: Reading data (Ctrl+C to stop)...\n")
            while True:
                data = client.driver.read_data()
                print(f"[{data['timestamp']}] "
                      f"HR: {data['heart_rate']:3d} BPM | "
                      f"SpO2: {data['spo2']:3d}% | "
                      f"Status: {data['status']}")
                time.sleep(args.interval)
        else:
            # Normal mode: send to API
            client.run(args.interval)
    finally:
        client.close()


if __name__ == '__main__':
    main()

