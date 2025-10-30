// MAX30102 Heart Rate Sensor Controller
// Handles initialization, configuration, and data acquisition

module hr_sensor_ctrl #(
    parameter CLK_FREQ = 100_000_000
)(
    input  wire        clk,
    input  wire        rst_n,
    
    // Control interface
    input  wire        enable,
    output reg         sensor_ready,
    
    // Data output
    output reg [17:0]  red_data,       // 18-bit RED LED data
    output reg [17:0]  ir_data,        // 18-bit IR LED data
    output reg         data_valid,
    
    // I2C interface to sensor
    inout  wire        sda,
    inout  wire        scl,
    
    // Status
    output reg [7:0]   fifo_count,
    output reg         error
);

    // MAX30102 I2C Address
    localparam SENSOR_ADDR = 7'h57;
    
    // MAX30102 Register addresses
    localparam REG_INT_STATUS1   = 8'h00;
    localparam REG_INT_STATUS2   = 8'h01;
    localparam REG_INT_ENABLE1   = 8'h02;
    localparam REG_INT_ENABLE2   = 8'h03;
    localparam REG_FIFO_WR_PTR   = 8'h04;
    localparam REG_FIFO_RD_PTR   = 8'h06;
    localparam REG_FIFO_DATA     = 8'h07;
    localparam REG_MODE_CONFIG   = 8'h09;
    localparam REG_SPO2_CONFIG   = 8'h0A;
    localparam REG_LED1_PA       = 8'h0C;  // Red LED
    localparam REG_LED2_PA       = 8'h0D;  // IR LED
    
    // Controller states
    localparam IDLE          = 4'd0;
    localparam INIT_START    = 4'd1;
    localparam INIT_WRITE    = 4'd2;
    localparam INIT_WAIT     = 4'd3;
    localparam READ_FIFO_CNT = 4'd4;
    localparam READ_FIFO     = 4'd5;
    localparam PARSE_DATA    = 4'd6;
    localparam WAIT_SAMPLE   = 4'd7;
    
    reg [3:0]  state;
    reg [3:0]  init_step;
    reg [23:0] wait_counter;
    
    // I2C master interface
    reg        i2c_start;
    reg        i2c_rw;
    reg [6:0]  i2c_addr;
    reg [7:0]  i2c_wr_data;
    reg [7:0]  i2c_num_bytes;
    wire [7:0] i2c_rd_data;
    wire       i2c_busy;
    wire       i2c_ack_error;
    wire       i2c_done;
    
    // Internal registers
    reg [7:0]  reg_addr;
    reg [7:0]  reg_data;
    reg [7:0]  fifo_samples;
    reg [2:0]  byte_index;
    reg [23:0] red_buffer;
    reg [23:0] ir_buffer;
    
    // Instantiate I2C master
    i2c_master #(
        .CLK_FREQ(CLK_FREQ),
        .I2C_FREQ(400_000)  // 400kHz fast mode
    ) i2c_inst (
        .clk(clk),
        .rst_n(rst_n),
        .start(i2c_start),
        .rw(i2c_rw),
        .slave_addr(i2c_addr),
        .wr_data(i2c_wr_data),
        .num_bytes(i2c_num_bytes),
        .rd_data(i2c_rd_data),
        .busy(i2c_busy),
        .ack_error(i2c_ack_error),
        .done(i2c_done),
        .sda(sda),
        .scl(scl)
    );
    
    // Main controller state machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            init_step <= 0;
            sensor_ready <= 0;
            data_valid <= 0;
            error <= 0;
            i2c_start <= 0;
            wait_counter <= 0;
            fifo_count <= 0;
            red_data <= 0;
            ir_data <= 0;
        end else begin
            data_valid <= 0;  // Default: pulse signal
            i2c_start <= 0;   // Default: clear start
            
            case (state)
                IDLE: begin
                    sensor_ready <= 0;
                    if (enable) begin
                        state <= INIT_START;
                        init_step <= 0;
                        error <= 0;
                    end
                end
                
                INIT_START: begin
                    // Initialize sensor with configuration
                    case (init_step)
                        4'd0: begin  // Reset
                            reg_addr <= REG_MODE_CONFIG;
                            reg_data <= 8'h40;  // Reset bit
                            state <= INIT_WRITE;
                        end
                        4'd1: begin  // Mode configuration (SpO2 + HR mode)
                            reg_addr <= REG_MODE_CONFIG;
                            reg_data <= 8'h03;  // SpO2 mode
                            state <= INIT_WRITE;
                        end
                        4'd2: begin  // SpO2 configuration
                            reg_addr <= REG_SPO2_CONFIG;
                            reg_data <= 8'h27;  // 100 sps, 411us pulse width, 18-bit resolution
                            state <= INIT_WRITE;
                        end
                        4'd3: begin  // LED1 (RED) pulse amplitude
                            reg_addr <= REG_LED1_PA;
                            reg_data <= 8'h24;  // 7.0mA
                            state <= INIT_WRITE;
                        end
                        4'd4: begin  // LED2 (IR) pulse amplitude
                            reg_addr <= REG_LED2_PA;
                            reg_data <= 8'h24;  // 7.0mA
                            state <= INIT_WRITE;
                        end
                        4'd5: begin  // Clear FIFO
                            reg_addr <= REG_FIFO_WR_PTR;
                            reg_data <= 8'h00;
                            state <= INIT_WRITE;
                        end
                        4'd6: begin
                            reg_addr <= REG_FIFO_RD_PTR;
                            reg_data <= 8'h00;
                            state <= INIT_WRITE;
                        end
                        4'd7: begin  // Initialization complete
                            sensor_ready <= 1;
                            state <= WAIT_SAMPLE;
                            wait_counter <= 0;
                        end
                        default: begin
                            state <= IDLE;
                        end
                    endcase
                end
                
                INIT_WRITE: begin
                    if (!i2c_busy && !i2c_start) begin
                        // First, write register address
                        i2c_addr <= SENSOR_ADDR;
                        i2c_rw <= 0;  // Write
                        i2c_wr_data <= reg_addr;
                        i2c_num_bytes <= 1;
                        i2c_start <= 1;
                        state <= INIT_WAIT;
                    end
                end
                
                INIT_WAIT: begin
                    if (i2c_done) begin
                        if (i2c_ack_error) begin
                            error <= 1;
                            state <= IDLE;
                        end else begin
                            // Write register data
                            i2c_wr_data <= reg_data;
                            i2c_start <= 1;
                            wait_counter <= 0;
                        end
                    end else if (i2c_done && wait_counter == 0) begin
                        wait_counter <= wait_counter + 1;
                    end else if (wait_counter > 0) begin
                        wait_counter <= wait_counter + 1;
                        if (wait_counter >= 1000) begin  // Small delay between init steps
                            init_step <= init_step + 1;
                            state <= INIT_START;
                        end
                    end
                end
                
                WAIT_SAMPLE: begin
                    // Wait for samples to be available (10ms @ 100 sps)
                    wait_counter <= wait_counter + 1;
                    if (wait_counter >= CLK_FREQ / 100) begin  // 10ms
                        state <= READ_FIFO_CNT;
                        wait_counter <= 0;
                    end
                end
                
                READ_FIFO_CNT: begin
                    // Read number of samples in FIFO
                    if (!i2c_busy && !i2c_start) begin
                        i2c_addr <= SENSOR_ADDR;
                        i2c_rw <= 0;
                        i2c_wr_data <= REG_FIFO_WR_PTR;
                        i2c_num_bytes <= 1;
                        i2c_start <= 1;
                        byte_index <= 0;
                    end else if (i2c_done && byte_index == 0) begin
                        // Now read the FIFO write pointer
                        i2c_rw <= 1;
                        i2c_num_bytes <= 1;
                        i2c_start <= 1;
                        byte_index <= 1;
                    end else if (i2c_done && byte_index == 1) begin
                        fifo_samples <= i2c_rd_data[4:0];  // Lower 5 bits
                        if (i2c_rd_data[4:0] > 0) begin
                            state <= READ_FIFO;
                            byte_index <= 0;
                        end else begin
                            state <= WAIT_SAMPLE;
                        end
                    end
                end
                
                READ_FIFO: begin
                    // Read FIFO data (6 bytes per sample: 3 for RED, 3 for IR)
                    if (!i2c_busy && !i2c_start && byte_index == 0) begin
                        // Write FIFO register address
                        i2c_addr <= SENSOR_ADDR;
                        i2c_rw <= 0;
                        i2c_wr_data <= REG_FIFO_DATA;
                        i2c_num_bytes <= 1;
                        i2c_start <= 1;
                        byte_index <= 1;
                    end else if (i2c_done && byte_index > 0 && byte_index <= 6) begin
                        // Read 6 bytes
                        i2c_rw <= 1;
                        i2c_num_bytes <= 1;
                        i2c_start <= 1;
                        
                        // Store data in buffers
                        case (byte_index)
                            3'd1: red_buffer[23:16] <= i2c_rd_data;
                            3'd2: red_buffer[15:8]  <= i2c_rd_data;
                            3'd3: red_buffer[7:0]   <= i2c_rd_data;
                            3'd4: ir_buffer[23:16]  <= i2c_rd_data;
                            3'd5: ir_buffer[15:8]   <= i2c_rd_data;
                            3'd6: ir_buffer[7:0]    <= i2c_rd_data;
                        endcase
                        
                        byte_index <= byte_index + 1;
                    end else if (i2c_done && byte_index == 7) begin
                        state <= PARSE_DATA;
                    end
                end
                
                PARSE_DATA: begin
                    // Extract 18-bit data (ignore lower 6 bits)
                    red_data <= red_buffer[23:6];
                    ir_data <= ir_buffer[23:6];
                    data_valid <= 1;
                    fifo_count <= fifo_samples;
                    state <= WAIT_SAMPLE;
                end
                
                default: state <= IDLE;
            endcase
        end
    end

endmodule

