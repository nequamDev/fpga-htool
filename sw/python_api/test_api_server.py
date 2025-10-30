#!/usr/bin/env python3
"""
Simple test API server for development and testing
Receives heart rate data via HTTP POST and logs it
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import json
from datetime import datetime


class HeartRateHandler(BaseHTTPRequestHandler):
    """HTTP request handler for heart rate data"""
    
    def do_POST(self):
        """Handle POST requests"""
        content_length = int(self.headers.get('Content-Length', 0))
        body = self.rfile.read(content_length)
        
        try:
            data = json.loads(body.decode('utf-8'))
            
            # Log received data
            timestamp = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
            print(f"\n[{timestamp}] Received heart rate data:")
            print(f"  Device ID:  {data.get('device_id', 'N/A')}")
            print(f"  Heart Rate: {data.get('heart_rate', 'N/A')} BPM")
            print(f"  SpO2:       {data.get('spo2', 'N/A')}%")
            print(f"  Status:     {data.get('status', 'N/A')}")
            print(f"  Timestamp:  {data.get('timestamp', 'N/A')}")
            
            # Send success response
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            
            response = {
                'status': 'success',
                'message': 'Heart rate data received',
                'timestamp': datetime.utcnow().isoformat() + 'Z'
            }
            self.wfile.write(json.dumps(response).encode('utf-8'))
            
        except json.JSONDecodeError:
            self.send_error(400, "Invalid JSON")
        except Exception as e:
            self.send_error(500, f"Server error: {e}")
    
    def log_message(self, format, *args):
        """Suppress default logging"""
        pass


def main():
    host = '0.0.0.0'
    port = 8000
    
    server = HTTPServer((host, port), HeartRateHandler)
    
    print("=" * 60)
    print("Heart Rate Test API Server")
    print("=" * 60)
    print(f"Listening on http://{host}:{port}")
    print(f"Endpoint: http://localhost:{port}/test")
    print("\nPress Ctrl+C to stop\n")
    print("=" * 60)
    
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n\nShutting down server...")
        server.shutdown()


if __name__ == '__main__':
    main()

