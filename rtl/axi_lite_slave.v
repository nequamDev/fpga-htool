// AXI4-Lite Slave Interface
// Provides memory-mapped register access from ARM processor

module axi_lite_slave #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32
)(
    input  wire                     clk,
    input  wire                     rst_n,
    
    // AXI4-Lite Write Address Channel
    input  wire [ADDR_WIDTH-1:0]    s_axi_awaddr,
    input  wire [2:0]               s_axi_awprot,
    input  wire                     s_axi_awvalid,
    output reg                      s_axi_awready,
    
    // AXI4-Lite Write Data Channel
    input  wire [DATA_WIDTH-1:0]    s_axi_wdata,
    input  wire [(DATA_WIDTH/8)-1:0] s_axi_wstrb,
    input  wire                     s_axi_wvalid,
    output reg                      s_axi_wready,
    
    // AXI4-Lite Write Response Channel
    output reg  [1:0]               s_axi_bresp,
    output reg                      s_axi_bvalid,
    input  wire                     s_axi_bready,
    
    // AXI4-Lite Read Address Channel
    input  wire [ADDR_WIDTH-1:0]    s_axi_araddr,
    input  wire [2:0]               s_axi_arprot,
    input  wire                     s_axi_arvalid,
    output reg                      s_axi_arready,
    
    // AXI4-Lite Read Data Channel
    output reg  [DATA_WIDTH-1:0]    s_axi_rdata,
    output reg  [1:0]               s_axi_rresp,
    output reg                      s_axi_rvalid,
    input  wire                     s_axi_rready,
    
    // Internal register interface
    output reg                      ctrl_enable,
    input  wire                     status_ready,
    input  wire [7:0]               heart_rate,
    input  wire [7:0]               spo2,
    input  wire                     hr_valid,
    input  wire [1:0]               sensor_status,
    input  wire [7:0]               fifo_count,
    input  wire [17:0]              fifo_red_data,
    input  wire [17:0]              fifo_ir_data,
    output reg  [7:0]               sample_rate_config
);

    // Register addresses (byte-aligned)
    localparam ADDR_CTRL_REG       = 5'h00;
    localparam ADDR_STATUS_REG     = 5'h04;
    localparam ADDR_HR_DATA_REG    = 5'h08;
    localparam ADDR_SPO2_DATA_REG  = 5'h0C;
    localparam ADDR_FIFO_COUNT_REG = 5'h10;
    localparam ADDR_FIFO_DATA_REG  = 5'h14;
    localparam ADDR_CONFIG_REG     = 5'h18;
    
    // Internal registers
    reg [DATA_WIDTH-1:0] ctrl_reg;
    reg [DATA_WIDTH-1:0] status_reg;
    reg [DATA_WIDTH-1:0] hr_data_reg;
    reg [DATA_WIDTH-1:0] spo2_data_reg;
    reg [DATA_WIDTH-1:0] fifo_count_reg;
    reg [DATA_WIDTH-1:0] fifo_data_reg;
    reg [DATA_WIDTH-1:0] config_reg;
    
    // Write state machine
    reg [1:0] wr_state;
    localparam WR_IDLE = 2'd0;
    localparam WR_DATA = 2'd1;
    localparam WR_RESP = 2'd2;
    
    reg [ADDR_WIDTH-1:0] wr_addr;
    
    // Read state machine
    reg [1:0] rd_state;
    localparam RD_IDLE = 2'd0;
    localparam RD_DATA = 2'd1;
    
    reg [ADDR_WIDTH-1:0] rd_addr;
    
    // Update status registers from sensor
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hr_data_reg <= 0;
            spo2_data_reg <= 0;
            fifo_count_reg <= 0;
            fifo_data_reg <= 0;
        end else begin
            // Update heart rate when valid
            if (hr_valid) begin
                hr_data_reg <= {24'b0, heart_rate};
                spo2_data_reg <= {24'b0, spo2};
            end
            
            // Update FIFO count
            fifo_count_reg <= {24'b0, fifo_count};
            
            // Update FIFO data (combine RED and IR)
            fifo_data_reg <= {14'b0, fifo_ir_data};
            
            // Update status register
            status_reg <= {29'b0, sensor_status, status_ready};
        end
    end
    
    // AXI Write Logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_state <= WR_IDLE;
            s_axi_awready <= 0;
            s_axi_wready <= 0;
            s_axi_bvalid <= 0;
            s_axi_bresp <= 2'b00;  // OKAY
            wr_addr <= 0;
            ctrl_reg <= 0;
            config_reg <= 32'h00000064;  // Default 100 samples/sec
        end else begin
            case (wr_state)
                WR_IDLE: begin
                    s_axi_awready <= 1;
                    s_axi_bvalid <= 0;
                    
                    if (s_axi_awvalid && s_axi_awready) begin
                        wr_addr <= s_axi_awaddr;
                        s_axi_awready <= 0;
                        wr_state <= WR_DATA;
                    end
                end
                
                WR_DATA: begin
                    s_axi_wready <= 1;
                    
                    if (s_axi_wvalid && s_axi_wready) begin
                        s_axi_wready <= 0;
                        
                        // Write to registers
                        case (wr_addr[6:2])
                            ADDR_CTRL_REG[6:2]: begin
                                ctrl_reg <= s_axi_wdata;
                            end
                            ADDR_CONFIG_REG[6:2]: begin
                                config_reg <= s_axi_wdata;
                            end
                            default: begin
                                // Read-only or invalid register
                            end
                        endcase
                        
                        s_axi_bresp <= 2'b00;  // OKAY
                        s_axi_bvalid <= 1;
                        wr_state <= WR_RESP;
                    end
                end
                
                WR_RESP: begin
                    if (s_axi_bready && s_axi_bvalid) begin
                        s_axi_bvalid <= 0;
                        wr_state <= WR_IDLE;
                    end
                end
                
                default: wr_state <= WR_IDLE;
            endcase
        end
    end
    
    // Extract control signals
    always @(*) begin
        ctrl_enable = ctrl_reg[0];
        sample_rate_config = config_reg[7:0];
    end
    
    // AXI Read Logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_state <= RD_IDLE;
            s_axi_arready <= 0;
            s_axi_rvalid <= 0;
            s_axi_rresp <= 2'b00;
            s_axi_rdata <= 0;
            rd_addr <= 0;
        end else begin
            case (rd_state)
                RD_IDLE: begin
                    s_axi_arready <= 1;
                    s_axi_rvalid <= 0;
                    
                    if (s_axi_arvalid && s_axi_arready) begin
                        rd_addr <= s_axi_araddr;
                        s_axi_arready <= 0;
                        rd_state <= RD_DATA;
                    end
                end
                
                RD_DATA: begin
                    // Read from registers
                    case (rd_addr[6:2])
                        ADDR_CTRL_REG[6:2]:       s_axi_rdata <= ctrl_reg;
                        ADDR_STATUS_REG[6:2]:     s_axi_rdata <= status_reg;
                        ADDR_HR_DATA_REG[6:2]:    s_axi_rdata <= hr_data_reg;
                        ADDR_SPO2_DATA_REG[6:2]:  s_axi_rdata <= spo2_data_reg;
                        ADDR_FIFO_COUNT_REG[6:2]: s_axi_rdata <= fifo_count_reg;
                        ADDR_FIFO_DATA_REG[6:2]:  s_axi_rdata <= fifo_data_reg;
                        ADDR_CONFIG_REG[6:2]:     s_axi_rdata <= config_reg;
                        default:                  s_axi_rdata <= 32'hDEADBEEF;
                    endcase
                    
                    s_axi_rresp <= 2'b00;  // OKAY
                    s_axi_rvalid <= 1;
                    
                    if (s_axi_rready && s_axi_rvalid) begin
                        s_axi_rvalid <= 0;
                        rd_state <= RD_IDLE;
                    end
                end
                
                default: rd_state <= RD_IDLE;
            endcase
        end
    end

endmodule

