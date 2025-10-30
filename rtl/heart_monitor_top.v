// Top-level Heart Monitor Module
// Integrates sensor controller, HR processor, and AXI interface

module heart_monitor_top #(
    parameter CLK_FREQ = 100_000_000,
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32
)(
    input  wire                     clk,
    input  wire                     rst_n,
    
    // AXI4-Lite Interface (to ARM processor)
    // Write Address Channel
    input  wire [ADDR_WIDTH-1:0]    s_axi_awaddr,
    input  wire [2:0]               s_axi_awprot,
    input  wire                     s_axi_awvalid,
    output wire                     s_axi_awready,
    
    // Write Data Channel
    input  wire [DATA_WIDTH-1:0]    s_axi_wdata,
    input  wire [(DATA_WIDTH/8)-1:0] s_axi_wstrb,
    input  wire                     s_axi_wvalid,
    output wire                     s_axi_wready,
    
    // Write Response Channel
    output wire [1:0]               s_axi_bresp,
    output wire                     s_axi_bvalid,
    input  wire                     s_axi_bready,
    
    // Read Address Channel
    input  wire [ADDR_WIDTH-1:0]    s_axi_araddr,
    input  wire [2:0]               s_axi_arprot,
    input  wire                     s_axi_arvalid,
    output wire                     s_axi_arready,
    
    // Read Data Channel
    output wire [DATA_WIDTH-1:0]    s_axi_rdata,
    output wire [1:0]               s_axi_rresp,
    output wire                     s_axi_rvalid,
    input  wire                     s_axi_rready,
    
    // I2C Interface (to MAX30102 sensor)
    inout  wire                     sensor_sda,
    inout  wire                     sensor_scl,
    
    // Status LEDs
    output wire                     led_ready,
    output wire                     led_heartbeat,
    output wire                     led_error
);

    // Internal signals
    wire        ctrl_enable;
    wire        sensor_ready;
    wire [7:0]  sensor_fifo_count;
    wire        sensor_error;
    
    wire [17:0] red_data;
    wire [17:0] ir_data;
    wire        data_valid;
    
    wire [7:0]  heart_rate;
    wire [7:0]  spo2;
    wire        hr_valid;
    wire [1:0]  hr_status;
    
    wire [7:0]  sample_rate_config;
    
    // LED outputs
    assign led_ready = sensor_ready;
    assign led_error = sensor_error;
    
    // Heartbeat LED (toggles with each valid heart rate reading)
    reg heartbeat_led;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            heartbeat_led <= 0;
        else if (hr_valid)
            heartbeat_led <= ~heartbeat_led;
    end
    assign led_heartbeat = heartbeat_led;
    
    // Instantiate HR Sensor Controller
    hr_sensor_ctrl #(
        .CLK_FREQ(CLK_FREQ)
    ) sensor_ctrl_inst (
        .clk(clk),
        .rst_n(rst_n),
        .enable(ctrl_enable),
        .sensor_ready(sensor_ready),
        .red_data(red_data),
        .ir_data(ir_data),
        .data_valid(data_valid),
        .sda(sensor_sda),
        .scl(sensor_scl),
        .fifo_count(sensor_fifo_count),
        .error(sensor_error)
    );
    
    // Instantiate HR Processor
    hr_processor #(
        .CLK_FREQ(CLK_FREQ),
        .SAMPLE_RATE(100)
    ) hr_proc_inst (
        .clk(clk),
        .rst_n(rst_n),
        .red_data(red_data),
        .ir_data(ir_data),
        .data_valid(data_valid),
        .heart_rate(heart_rate),
        .spo2(spo2),
        .hr_valid(hr_valid),
        .status(hr_status)
    );
    
    // Instantiate AXI-Lite Slave Interface
    axi_lite_slave #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) axi_slave_inst (
        .clk(clk),
        .rst_n(rst_n),
        
        // AXI Interface
        .s_axi_awaddr(s_axi_awaddr),
        .s_axi_awprot(s_axi_awprot),
        .s_axi_awvalid(s_axi_awvalid),
        .s_axi_awready(s_axi_awready),
        
        .s_axi_wdata(s_axi_wdata),
        .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid),
        .s_axi_wready(s_axi_wready),
        
        .s_axi_bresp(s_axi_bresp),
        .s_axi_bvalid(s_axi_bvalid),
        .s_axi_bready(s_axi_bready),
        
        .s_axi_araddr(s_axi_araddr),
        .s_axi_arprot(s_axi_arprot),
        .s_axi_arvalid(s_axi_arvalid),
        .s_axi_arready(s_axi_arready),
        
        .s_axi_rdata(s_axi_rdata),
        .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid),
        .s_axi_rready(s_axi_rready),
        
        // Internal registers
        .ctrl_enable(ctrl_enable),
        .status_ready(sensor_ready),
        .heart_rate(heart_rate),
        .spo2(spo2),
        .hr_valid(hr_valid),
        .sensor_status(hr_status),
        .fifo_count(sensor_fifo_count),
        .fifo_red_data(red_data),
        .fifo_ir_data(ir_data),
        .sample_rate_config(sample_rate_config)
    );

endmodule

