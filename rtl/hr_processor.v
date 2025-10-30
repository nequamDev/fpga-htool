// Heart Rate Processor
// Calculates heart rate (BPM) and SpO2 from PPG signals

module hr_processor #(
    parameter CLK_FREQ = 100_000_000,
    parameter SAMPLE_RATE = 100  // Samples per second
)(
    input  wire        clk,
    input  wire        rst_n,
    
    // Input data from sensor
    input  wire [17:0] red_data,
    input  wire [17:0] ir_data,
    input  wire        data_valid,
    
    // Processed output
    output reg  [7:0]  heart_rate,     // Heart rate in BPM
    output reg  [7:0]  spo2,           // SpO2 percentage
    output reg         hr_valid,       // Heart rate data valid
    output reg  [1:0]  status          // 0=Good, 1=Finger Off, 2=Calculating, 3=Error
);

    // Peak detection parameters
    localparam WINDOW_SIZE = 100;      // 1 second window at 100 sps
    localparam MIN_PEAK_DIST = 30;     // Minimum 300ms between peaks (200 BPM max)
    localparam MAX_PEAK_DIST = 200;    // Maximum 2s between peaks (30 BPM min)
    
    // Signal buffer for peak detection
    reg [17:0] ir_buffer [0:WINDOW_SIZE-1];
    reg [7:0]  buffer_idx;
    reg [7:0]  sample_count;
    
    // Peak detection
    reg [17:0] threshold;
    reg [17:0] max_val;
    reg [17:0] min_val;
    reg [7:0]  peak_count;
    reg [7:0]  peak_distances [0:7];
    reg [2:0]  peak_idx;
    reg [7:0]  samples_since_peak;
    reg        prev_above_threshold;
    
    // AC/DC component extraction for SpO2
    reg [31:0] red_dc_sum;
    reg [31:0] ir_dc_sum;
    reg [31:0] red_ac_sum;
    reg [31:0] ir_ac_sum;
    reg [17:0] red_max;
    reg [17:0] red_min;
    reg [17:0] ir_max;
    reg [17:0] ir_min;
    
    // Calculation variables
    reg [15:0] avg_peak_distance;
    reg [31:0] ratio;
    
    integer i;
    
    // Status codes
    localparam STATUS_GOOD = 2'd0;
    localparam STATUS_FINGER_OFF = 2'd1;
    localparam STATUS_CALCULATING = 2'd2;
    localparam STATUS_ERROR = 2'd3;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            buffer_idx <= 0;
            sample_count <= 0;
            heart_rate <= 0;
            spo2 <= 0;
            hr_valid <= 0;
            status <= STATUS_CALCULATING;
            peak_count <= 0;
            peak_idx <= 0;
            samples_since_peak <= 0;
            prev_above_threshold <= 0;
            max_val <= 0;
            min_val <= 18'h3FFFF;
            threshold <= 0;
            red_dc_sum <= 0;
            ir_dc_sum <= 0;
            red_ac_sum <= 0;
            ir_ac_sum <= 0;
            red_max <= 0;
            red_min <= 18'h3FFFF;
            ir_max <= 0;
            ir_min <= 18'h3FFFF;
            
            for (i = 0; i < WINDOW_SIZE; i = i + 1) begin
                ir_buffer[i] <= 0;
            end
            for (i = 0; i < 8; i = i + 1) begin
                peak_distances[i] <= 0;
            end
        end else begin
            hr_valid <= 0;  // Pulse signal
            
            if (data_valid) begin
                // Check if finger is on sensor (signal strength)
                if (ir_data < 18'd10000) begin  // Too weak signal
                    status <= STATUS_FINGER_OFF;
                    sample_count <= 0;
                    peak_count <= 0;
                end else begin
                    if (status == STATUS_FINGER_OFF) begin
                        status <= STATUS_CALCULATING;
                    end
                    
                    // Store sample in circular buffer
                    ir_buffer[buffer_idx] <= ir_data;
                    buffer_idx <= (buffer_idx == WINDOW_SIZE - 1) ? 0 : buffer_idx + 1;
                    sample_count <= (sample_count < WINDOW_SIZE) ? sample_count + 1 : sample_count;
                    
                    // Update min/max for adaptive threshold
                    if (ir_data > max_val) max_val <= ir_data;
                    if (ir_data < min_val) min_val <= ir_data;
                    
                    // Update red min/max for SpO2
                    if (red_data > red_max) red_max <= red_data;
                    if (red_data < red_min) red_min <= red_data;
                    if (ir_data > ir_max) ir_max <= ir_data;
                    if (ir_data < ir_min) ir_min <= ir_data;
                    
                    // Calculate adaptive threshold (midpoint between min and max)
                    threshold <= min_val + ((max_val - min_val) >> 1);
                    
                    // Peak detection
                    samples_since_peak <= samples_since_peak + 1;
                    
                    if (ir_data > threshold && !prev_above_threshold && samples_since_peak >= MIN_PEAK_DIST) begin
                        // Rising edge detection (peak found)
                        if (peak_count < 8) begin
                            peak_distances[peak_idx] <= samples_since_peak;
                            peak_idx <= peak_idx + 1;
                            peak_count <= peak_count + 1;
                        end else begin
                            // Shift and add new peak
                            for (i = 0; i < 7; i = i + 1) begin
                                peak_distances[i] <= peak_distances[i + 1];
                            end
                            peak_distances[7] <= samples_since_peak;
                        end
                        samples_since_peak <= 0;
                    end
                    
                    prev_above_threshold <= (ir_data > threshold);
                    
                    // Calculate heart rate when we have enough peaks
                    if (sample_count >= WINDOW_SIZE && peak_count >= 4) begin
                        // Calculate average peak distance
                        avg_peak_distance = 0;
                        for (i = 0; i < (peak_count < 8 ? peak_count : 8); i = i + 1) begin
                            avg_peak_distance = avg_peak_distance + peak_distances[i];
                        end
                        avg_peak_distance = avg_peak_distance / (peak_count < 8 ? peak_count : 8);
                        
                        // Convert to BPM: (60 * sample_rate) / avg_peak_distance
                        if (avg_peak_distance > 0) begin
                            heart_rate <= (60 * SAMPLE_RATE) / avg_peak_distance;
                            hr_valid <= 1;
                            
                            // Calculate SpO2
                            // SpO2 = 110 - 25 * R, where R = (AC_red/DC_red) / (AC_ir/DC_ir)
                            red_dc_sum <= red_max + red_min;
                            ir_dc_sum <= ir_max + ir_min;
                            red_ac_sum <= red_max - red_min;
                            ir_ac_sum <= ir_max - ir_min;
                            
                            // Simplified SpO2 calculation
                            if (ir_dc_sum > 0 && red_dc_sum > 0 && ir_ac_sum > 0) begin
                                // R = (red_ac/red_dc) / (ir_ac/ir_dc)
                                // Simplified: R ≈ (red_ac * ir_dc) / (ir_ac * red_dc)
                                ratio = (red_ac_sum * ir_dc_sum * 100) / (ir_ac_sum * red_dc_sum);
                                
                                // SpO2 ≈ 110 - 25*R/100
                                if (ratio < 440) begin  // Valid SpO2 range
                                    spo2 <= 110 - (ratio >> 2);  // Divide by 4 ≈ 25/100
                                    if (spo2 > 100) spo2 <= 100;
                                    if (spo2 < 70) spo2 <= 70;
                                end else begin
                                    spo2 <= 95;  // Default reasonable value
                                end
                            end else begin
                                spo2 <= 98;  // Default
                            end
                            
                            status <= STATUS_GOOD;
                        end
                    end else begin
                        status <= STATUS_CALCULATING;
                    end
                    
                    // Reset min/max periodically (every 2 seconds)
                    if (sample_count == WINDOW_SIZE) begin
                        max_val <= 0;
                        min_val <= 18'h3FFFF;
                        red_max <= 0;
                        red_min <= 18'h3FFFF;
                        ir_max <= 0;
                        ir_min <= 18'h3FFFF;
                    end
                end
            end
        end
    end

endmodule

