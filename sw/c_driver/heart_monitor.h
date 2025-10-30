// Heart Monitor Driver Header
// Memory-mapped I/O interface for heart monitor hardware

#ifndef HEART_MONITOR_H
#define HEART_MONITOR_H

#include <stdint.h>
#include <stdbool.h>

// Base address of the heart monitor peripheral
// This should be set based on your Vivado address assignment
#define HEART_MONITOR_BASE_ADDR 0xA0000000

// Register offsets
#define REG_CTRL           0x00
#define REG_STATUS         0x04
#define REG_HR_DATA        0x08
#define REG_SPO2_DATA      0x0C
#define REG_FIFO_COUNT     0x10
#define REG_FIFO_DATA      0x14
#define REG_CONFIG         0x18

// Control register bits
#define CTRL_ENABLE        (1 << 0)

// Status register bits
#define STATUS_READY       (1 << 0)
#define STATUS_MASK        (3 << 1)
#define STATUS_GOOD        (0 << 1)
#define STATUS_FINGER_OFF  (1 << 1)
#define STATUS_CALCULATING (2 << 1)
#define STATUS_ERROR       (3 << 1)

// Data structure for heart monitor readings
typedef struct {
    uint8_t heart_rate;      // BPM
    uint8_t spo2;            // Percentage (0-100)
    uint8_t status;          // Status code
    bool sensor_ready;       // Sensor ready flag
    uint8_t fifo_count;      // Number of samples in FIFO
    uint32_t timestamp;      // Unix timestamp
} heart_monitor_data_t;

// Function prototypes

/**
 * Initialize the heart monitor driver
 * Returns: 0 on success, -1 on error
 */
int heart_monitor_init(void);

/**
 * Close the heart monitor driver
 */
void heart_monitor_close(void);

/**
 * Enable/disable the heart monitor
 * @param enable: true to enable, false to disable
 */
void heart_monitor_enable(bool enable);

/**
 * Check if sensor is ready
 * Returns: true if ready, false otherwise
 */
bool heart_monitor_is_ready(void);

/**
 * Read current heart rate and SpO2 data
 * @param data: pointer to structure to store data
 * Returns: 0 on success, -1 on error
 */
int heart_monitor_read(heart_monitor_data_t *data);

/**
 * Get status string from status code
 * @param status: status code
 * Returns: string description
 */
const char* heart_monitor_status_str(uint8_t status);

/**
 * Configure sample rate
 * @param rate: samples per second (typically 50, 100, 200, 400)
 */
void heart_monitor_set_sample_rate(uint8_t rate);

#endif // HEART_MONITOR_H

