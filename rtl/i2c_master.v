// I2C Master Controller
// Supports 100kHz and 400kHz I2C communication
// Compatible with MAX30102 and other I2C devices

module i2c_master #(
    parameter CLK_FREQ = 100_000_000,  // System clock frequency in Hz
    parameter I2C_FREQ = 100_000       // I2C clock frequency in Hz (100kHz or 400kHz)
)(
    input  wire        clk,
    input  wire        rst_n,
    
    // Control interface
    input  wire        start,          // Start transaction
    input  wire        rw,             // 1=Read, 0=Write
    input  wire [6:0]  slave_addr,     // 7-bit slave address
    input  wire [7:0]  wr_data,        // Data to write
    input  wire [7:0]  num_bytes,      // Number of bytes to transfer
    
    output reg  [7:0]  rd_data,        // Data read
    output reg         busy,           // Transaction in progress
    output reg         ack_error,      // ACK not received
    output reg         done,           // Transaction complete
    
    // I2C bus
    inout  wire        sda,
    inout  wire        scl
);

    // I2C state machine states
    localparam IDLE      = 4'd0;
    localparam START     = 4'd1;
    localparam ADDR      = 4'd2;
    localparam ACK_ADDR  = 4'd3;
    localparam WRITE     = 4'd4;
    localparam ACK_WR    = 4'd5;
    localparam READ      = 4'd6;
    localparam ACK_RD    = 4'd7;
    localparam STOP      = 4'd8;
    
    // Clock divider for I2C clock generation
    localparam DIVIDER = CLK_FREQ / (I2C_FREQ * 4);
    
    reg [3:0]  state;
    reg [15:0] clk_div_count;
    reg [2:0]  bit_count;
    reg [7:0]  shift_reg;
    reg [7:0]  byte_count;
    
    // I2C clock enable (4x I2C frequency for state machine)
    reg i2c_clk_en;
    reg [1:0] i2c_phase;  // 0-3 for quarter periods
    
    // SDA and SCL control
    reg sda_out;
    reg scl_out;
    reg sda_oe;   // SDA output enable
    reg scl_oe;   // SCL output enable
    
    // Tri-state buffers
    assign sda = sda_oe ? sda_out : 1'bz;
    assign scl = scl_oe ? scl_out : 1'bz;
    
    // Clock divider
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_div_count <= 0;
            i2c_clk_en <= 0;
        end else begin
            if (clk_div_count >= DIVIDER - 1) begin
                clk_div_count <= 0;
                i2c_clk_en <= 1;
            end else begin
                clk_div_count <= clk_div_count + 1;
                i2c_clk_en <= 0;
            end
        end
    end
    
    // I2C phase counter
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            i2c_phase <= 0;
        end else if (i2c_clk_en) begin
            i2c_phase <= i2c_phase + 1;
        end
    end
    
    // Main state machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            busy <= 0;
            done <= 0;
            ack_error <= 0;
            sda_out <= 1;
            scl_out <= 1;
            sda_oe <= 0;
            scl_oe <= 0;
            bit_count <= 0;
            byte_count <= 0;
            shift_reg <= 0;
            rd_data <= 0;
        end else begin
            done <= 0;  // Default: clear done flag
            
            if (i2c_clk_en) begin
                case (state)
                    IDLE: begin
                        sda_out <= 1;
                        scl_out <= 1;
                        sda_oe <= 0;
                        scl_oe <= 0;
                        busy <= 0;
                        ack_error <= 0;
                        
                        if (start) begin
                            busy <= 1;
                            byte_count <= 0;
                            state <= START;
                        end
                    end
                    
                    START: begin
                        // Generate START condition: SDA falls while SCL is high
                        case (i2c_phase)
                            2'd0: begin
                                sda_oe <= 1;
                                scl_oe <= 1;
                                sda_out <= 1;
                                scl_out <= 1;
                            end
                            2'd1: begin
                                sda_out <= 0;  // SDA goes low
                            end
                            2'd2: begin
                                scl_out <= 0;  // SCL goes low
                            end
                            2'd3: begin
                                // Prepare address byte
                                shift_reg <= {slave_addr, rw};
                                bit_count <= 0;
                                state <= ADDR;
                            end
                        endcase
                    end
                    
                    ADDR: begin
                        // Send address + R/W bit
                        case (i2c_phase)
                            2'd0: scl_out <= 0;
                            2'd1: begin
                                sda_out <= shift_reg[7];
                                shift_reg <= {shift_reg[6:0], 1'b0};
                            end
                            2'd2: scl_out <= 1;
                            2'd3: begin
                                if (bit_count == 7) begin
                                    state <= ACK_ADDR;
                                    bit_count <= 0;
                                end else begin
                                    bit_count <= bit_count + 1;
                                end
                            end
                        endcase
                    end
                    
                    ACK_ADDR: begin
                        // Check ACK from slave
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 0;  // Release SDA
                            end
                            2'd1: ;
                            2'd2: begin
                                scl_out <= 1;
                                if (sda == 1) begin
                                    ack_error <= 1;
                                    state <= STOP;
                                end
                            end
                            2'd3: begin
                                if (!ack_error) begin
                                    if (rw) begin
                                        state <= READ;
                                        bit_count <= 0;
                                    end else begin
                                        shift_reg <= wr_data;
                                        state <= WRITE;
                                        bit_count <= 0;
                                    end
                                end
                            end
                        endcase
                    end
                    
                    WRITE: begin
                        // Write data byte
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 1;
                            end
                            2'd1: begin
                                sda_out <= shift_reg[7];
                                shift_reg <= {shift_reg[6:0], 1'b0};
                            end
                            2'd2: scl_out <= 1;
                            2'd3: begin
                                if (bit_count == 7) begin
                                    state <= ACK_WR;
                                    bit_count <= 0;
                                end else begin
                                    bit_count <= bit_count + 1;
                                end
                            end
                        endcase
                    end
                    
                    ACK_WR: begin
                        // Check ACK after write
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 0;
                            end
                            2'd1: ;
                            2'd2: begin
                                scl_out <= 1;
                                if (sda == 1) begin
                                    ack_error <= 1;
                                end
                            end
                            2'd3: begin
                                byte_count <= byte_count + 1;
                                if (byte_count >= num_bytes - 1 || ack_error) begin
                                    state <= STOP;
                                end else begin
                                    state <= WRITE;
                                    shift_reg <= wr_data;  // Next byte
                                end
                            end
                        endcase
                    end
                    
                    READ: begin
                        // Read data byte
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 0;  // Release SDA for slave to drive
                            end
                            2'd1: ;
                            2'd2: scl_out <= 1;
                            2'd3: begin
                                shift_reg <= {shift_reg[6:0], sda};
                                if (bit_count == 7) begin
                                    rd_data <= {shift_reg[6:0], sda};
                                    state <= ACK_RD;
                                    bit_count <= 0;
                                end else begin
                                    bit_count <= bit_count + 1;
                                end
                            end
                        endcase
                    end
                    
                    ACK_RD: begin
                        // Send ACK/NACK after read
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 1;
                            end
                            2'd1: begin
                                byte_count <= byte_count + 1;
                                // NACK on last byte, ACK otherwise
                                sda_out <= (byte_count >= num_bytes - 1) ? 1 : 0;
                            end
                            2'd2: scl_out <= 1;
                            2'd3: begin
                                if (byte_count >= num_bytes) begin
                                    state <= STOP;
                                end else begin
                                    state <= READ;
                                end
                            end
                        endcase
                    end
                    
                    STOP: begin
                        // Generate STOP condition: SDA rises while SCL is high
                        case (i2c_phase)
                            2'd0: begin
                                scl_out <= 0;
                                sda_oe <= 1;
                                sda_out <= 0;
                            end
                            2'd1: scl_out <= 1;
                            2'd2: sda_out <= 1;
                            2'd3: begin
                                done <= 1;
                                state <= IDLE;
                            end
                        endcase
                    end
                    
                    default: state <= IDLE;
                endcase
            end
        end
    end

endmodule

