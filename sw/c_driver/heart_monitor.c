// Heart Monitor Driver Implementation
// ARM Cortex-A53 driver for Zynq UltraScale+ heart monitor

#include "heart_monitor.h"
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <time.h>
#include <string.h>

// Memory-mapped I/O pointer
static volatile uint32_t *heart_monitor_regs = NULL;
static int mem_fd = -1;

// Register access macros
#define READ_REG(offset)  (heart_monitor_regs[(offset) / 4])
#define WRITE_REG(offset, value)  (heart_monitor_regs[(offset) / 4] = (value))

int heart_monitor_init(void) {
    // Open /dev/mem for memory-mapped I/O
    mem_fd = open("/dev/mem", O_RDWR | O_SYNC);
    if (mem_fd < 0) {
        perror("Failed to open /dev/mem");
        return -1;
    }
    
    // Map the heart monitor peripheral registers
    heart_monitor_regs = (volatile uint32_t *)mmap(
        NULL,
        4096,  // Page size
        PROT_READ | PROT_WRITE,
        MAP_SHARED,
        mem_fd,
        HEART_MONITOR_BASE_ADDR
    );
    
    if (heart_monitor_regs == MAP_FAILED) {
        perror("Failed to mmap heart monitor registers");
        close(mem_fd);
        mem_fd = -1;
        return -1;
    }
    
    printf("Heart monitor driver initialized at 0x%08X\n", HEART_MONITOR_BASE_ADDR);
    
    // Enable the heart monitor
    heart_monitor_enable(true);
    
    return 0;
}

void heart_monitor_close(void) {
    if (heart_monitor_regs != NULL && heart_monitor_regs != MAP_FAILED) {
        // Disable the heart monitor
        heart_monitor_enable(false);
        
        // Unmap memory
        munmap((void *)heart_monitor_regs, 4096);
        heart_monitor_regs = NULL;
    }
    
    if (mem_fd >= 0) {
        close(mem_fd);
        mem_fd = -1;
    }
    
    printf("Heart monitor driver closed\n");
}

void heart_monitor_enable(bool enable) {
    if (heart_monitor_regs == NULL) {
        fprintf(stderr, "Heart monitor not initialized\n");
        return;
    }
    
    uint32_t ctrl = READ_REG(REG_CTRL);
    if (enable) {
        ctrl |= CTRL_ENABLE;
    } else {
        ctrl &= ~CTRL_ENABLE;
    }
    WRITE_REG(REG_CTRL, ctrl);
    
    printf("Heart monitor %s\n", enable ? "enabled" : "disabled");
}

bool heart_monitor_is_ready(void) {
    if (heart_monitor_regs == NULL) {
        return false;
    }
    
    uint32_t status = READ_REG(REG_STATUS);
    return (status & STATUS_READY) != 0;
}

int heart_monitor_read(heart_monitor_data_t *data) {
    if (heart_monitor_regs == NULL) {
        fprintf(stderr, "Heart monitor not initialized\n");
        return -1;
    }
    
    if (data == NULL) {
        fprintf(stderr, "Invalid data pointer\n");
        return -1;
    }
    
    // Read all registers
    uint32_t status = READ_REG(REG_STATUS);
    uint32_t hr = READ_REG(REG_HR_DATA);
    uint32_t spo2 = READ_REG(REG_SPO2_DATA);
    uint32_t fifo_count = READ_REG(REG_FIFO_COUNT);
    
    // Fill data structure
    data->sensor_ready = (status & STATUS_READY) != 0;
    data->status = (status & STATUS_MASK) >> 1;
    data->heart_rate = hr & 0xFF;
    data->spo2 = spo2 & 0xFF;
    data->fifo_count = fifo_count & 0xFF;
    data->timestamp = (uint32_t)time(NULL);
    
    return 0;
}

const char* heart_monitor_status_str(uint8_t status) {
    switch (status) {
        case 0: return "Good";
        case 1: return "Finger Off";
        case 2: return "Calculating";
        case 3: return "Error";
        default: return "Unknown";
    }
}

void heart_monitor_set_sample_rate(uint8_t rate) {
    if (heart_monitor_regs == NULL) {
        fprintf(stderr, "Heart monitor not initialized\n");
        return;
    }
    
    WRITE_REG(REG_CONFIG, rate);
    printf("Sample rate set to %d sps\n", rate);
}

// Example main function for testing
#ifdef STANDALONE_TEST
int main(int argc, char *argv[]) {
    printf("Heart Monitor Test Program\n");
    printf("===========================\n\n");
    
    // Initialize driver
    if (heart_monitor_init() != 0) {
        fprintf(stderr, "Failed to initialize heart monitor\n");
        return 1;
    }
    
    // Wait for sensor to be ready
    printf("Waiting for sensor...\n");
    int timeout = 100;  // 10 seconds
    while (!heart_monitor_is_ready() && timeout > 0) {
        usleep(100000);  // 100ms
        timeout--;
    }
    
    if (!heart_monitor_is_ready()) {
        fprintf(stderr, "Sensor not ready after timeout\n");
        heart_monitor_close();
        return 1;
    }
    
    printf("Sensor ready! Starting measurements...\n\n");
    
    // Read data continuously
    heart_monitor_data_t data;
    for (int i = 0; i < 100; i++) {
        if (heart_monitor_read(&data) == 0) {
            printf("[%u] HR: %3d BPM | SpO2: %3d%% | Status: %s\n",
                   data.timestamp,
                   data.heart_rate,
                   data.spo2,
                   heart_monitor_status_str(data.status));
        }
        
        sleep(1);  // Read every second
    }
    
    // Clean up
    heart_monitor_close();
    
    return 0;
}
#endif

