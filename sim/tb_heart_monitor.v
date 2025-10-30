// Testbench for complete Heart Monitor system

`timescale 1ns / 1ps

module tb_heart_monitor;

    parameter CLK_PERIOD = 10;  // 100MHz = 10ns
    
    // Clock and reset
    reg clk;
    reg rst_n;
    
    // AXI4-Lite signals
    reg [31:0]  s_axi_awaddr;
    reg [2:0]   s_axi_awprot;
    reg         s_axi_awvalid;
    wire        s_axi_awready;
    
    reg [31:0]  s_axi_wdata;
    reg [3:0]   s_axi_wstrb;
    reg         s_axi_wvalid;
    wire        s_axi_wready;
    
    wire [1:0]  s_axi_bresp;
    wire        s_axi_bvalid;
    reg         s_axi_bready;
    
    reg [31:0]  s_axi_araddr;
    reg [2:0]   s_axi_arprot;
    reg         s_axi_arvalid;
    wire        s_axi_arready;
    
    wire [31:0] s_axi_rdata;
    wire [1:0]  s_axi_rresp;
    wire        s_axi_rvalid;
    reg         s_axi_rready;
    
    // I2C signals
    wire sensor_sda;
    wire sensor_scl;
    
    // Status LEDs
    wire led_ready;
    wire led_heartbeat;
    wire led_error;
    
    // Instantiate heart monitor top
    heart_monitor_top #(
        .CLK_FREQ(100_000_000)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        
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
        
        .sensor_sda(sensor_sda),
        .sensor_scl(sensor_scl),
        
        .led_ready(led_ready),
        .led_heartbeat(led_heartbeat),
        .led_error(led_error)
    );
    
    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // AXI write task
    task axi_write;
        input [31:0] addr;
        input [31:0] data;
        begin
            @(posedge clk);
            s_axi_awaddr = addr;
            s_axi_awvalid = 1;
            s_axi_awprot = 0;
            
            s_axi_wdata = data;
            s_axi_wstrb = 4'hF;
            s_axi_wvalid = 1;
            s_axi_bready = 1;
            
            wait(s_axi_awready);
            @(posedge clk);
            s_axi_awvalid = 0;
            
            wait(s_axi_wready);
            @(posedge clk);
            s_axi_wvalid = 0;
            
            wait(s_axi_bvalid);
            @(posedge clk);
            s_axi_bready = 0;
            
            $display("%t: AXI Write: addr=0x%08X, data=0x%08X", $time, addr, data);
        end
    endtask
    
    // AXI read task
    task axi_read;
        input [31:0] addr;
        output [31:0] data;
        begin
            @(posedge clk);
            s_axi_araddr = addr;
            s_axi_arvalid = 1;
            s_axi_arprot = 0;
            s_axi_rready = 1;
            
            wait(s_axi_arready);
            @(posedge clk);
            s_axi_arvalid = 0;
            
            wait(s_axi_rvalid);
            @(posedge clk);
            data = s_axi_rdata;
            s_axi_rready = 0;
            
            $display("%t: AXI Read: addr=0x%08X, data=0x%08X", $time, addr, data);
        end
    endtask
    
    // Test sequence
    reg [31:0] read_data;
    
    initial begin
        $dumpfile("tb_heart_monitor.vcd");
        $dumpvars(0, tb_heart_monitor);
        
        // Initialize
        rst_n = 0;
        s_axi_awaddr = 0;
        s_axi_awprot = 0;
        s_axi_awvalid = 0;
        s_axi_wdata = 0;
        s_axi_wstrb = 0;
        s_axi_wvalid = 0;
        s_axi_bready = 0;
        s_axi_araddr = 0;
        s_axi_arprot = 0;
        s_axi_arvalid = 0;
        s_axi_rready = 0;
        
        #100;
        rst_n = 1;
        #100;
        
        $display("\n=== Heart Monitor System Testbench ===\n");
        
        // Test 1: Read initial status
        $display("Test 1: Read initial status");
        axi_read(32'h04, read_data);
        $display("  Status: 0x%08X", read_data);
        
        #1000;
        
        // Test 2: Enable the heart monitor
        $display("\nTest 2: Enable heart monitor");
        axi_write(32'h00, 32'h01);
        
        #1000;
        
        // Test 3: Read status after enable
        $display("\nTest 3: Read status after enable");
        axi_read(32'h04, read_data);
        
        #1000;
        
        // Test 4: Read heart rate data
        $display("\nTest 4: Read heart rate");
        axi_read(32'h08, read_data);
        $display("  Heart Rate: %d BPM", read_data[7:0]);
        
        #1000;
        
        // Test 5: Read SpO2 data
        $display("\nTest 5: Read SpO2");
        axi_read(32'h0C, read_data);
        $display("  SpO2: %d%%", read_data[7:0]);
        
        #10000;
        
        $display("\n=== Testbench Complete ===");
        $finish;
    end
    
    // Monitor LEDs
    always @(led_ready or led_heartbeat or led_error) begin
        $display("%t: LEDs - Ready:%b Heartbeat:%b Error:%b", 
                 $time, led_ready, led_heartbeat, led_error);
    end
    
    // Timeout
    initial begin
        #10_000_000;  // 10ms
        $display("\n✗ Timeout!");
        $finish;
    end

endmodule

