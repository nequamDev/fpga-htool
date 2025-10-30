// Testbench for I2C Master Controller

`timescale 1ns / 1ps

module tb_i2c_master;

    // Clock and reset
    reg clk;
    reg rst_n;
    
    // Control interface
    reg        start;
    reg        rw;
    reg [6:0]  slave_addr;
    reg [7:0]  wr_data;
    reg [7:0]  num_bytes;
    
    wire [7:0] rd_data;
    wire       busy;
    wire       ack_error;
    wire       done;
    
    // I2C bus
    wire sda;
    wire scl;
    
    // Pull-ups for I2C bus
    reg sda_pullup;
    reg scl_pullup;
    assign sda = sda_pullup ? 1'bz : 1'b0;
    assign scl = scl_pullup ? 1'bz : 1'b0;
    
    // Simple I2C slave simulation
    reg slave_sda;
    reg [7:0] slave_data;
    integer bit_count;
    
    // Instantiate I2C master
    i2c_master #(
        .CLK_FREQ(10_000_000),  // 10MHz for faster simulation
        .I2C_FREQ(100_000)      // 100kHz I2C
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .rw(rw),
        .slave_addr(slave_addr),
        .wr_data(wr_data),
        .num_bytes(num_bytes),
        .rd_data(rd_data),
        .busy(busy),
        .ack_error(ack_error),
        .done(done),
        .sda(sda),
        .scl(scl)
    );
    
    // Clock generation (10MHz = 100ns period)
    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end
    
    // I2C bus pull-ups
    initial begin
        sda_pullup = 1;
        scl_pullup = 1;
    end
    
    // Test sequence
    initial begin
        $dumpfile("tb_i2c_master.vcd");
        $dumpvars(0, tb_i2c_master);
        
        // Initialize
        rst_n = 0;
        start = 0;
        rw = 0;
        slave_addr = 7'h57;  // MAX30102 address
        wr_data = 8'h00;
        num_bytes = 1;
        slave_sda = 1;
        
        // Reset
        #200;
        rst_n = 1;
        #200;
        
        $display("=== I2C Master Testbench ===");
        $display("Time\t\tOperation");
        $display("----\t\t---------");
        
        // Test 1: Write single byte
        $display("%t\tTest 1: Write single byte", $time);
        @(posedge clk);
        slave_addr = 7'h57;
        rw = 0;  // Write
        wr_data = 8'hA5;
        num_bytes = 1;
        start = 1;
        @(posedge clk);
        start = 0;
        
        // Wait for transaction to complete
        wait(done);
        @(posedge clk);
        
        if (ack_error)
            $display("%t\t✗ ACK Error detected", $time);
        else
            $display("%t\t✓ Write completed successfully", $time);
        
        #1000;
        
        // Test 2: Read single byte
        $display("%t\tTest 2: Read single byte", $time);
        @(posedge clk);
        rw = 1;  // Read
        num_bytes = 1;
        slave_data = 8'h42;
        start = 1;
        @(posedge clk);
        start = 0;
        
        wait(done);
        @(posedge clk);
        
        if (!ack_error)
            $display("%t\t✓ Read completed: 0x%02X", $time, rd_data);
        else
            $display("%t\t✗ Read failed", $time);
        
        #1000;
        
        // End simulation
        $display("\n=== Testbench Complete ===");
        $finish;
    end
    
    // Simple slave ACK generation
    always @(negedge scl) begin
        if (!rst_n) begin
            bit_count = 0;
        end else begin
            bit_count = bit_count + 1;
            // Send ACK after every 8 bits
            if (bit_count % 9 == 0) begin
                sda_pullup = 0;  // ACK (pull SDA low)
                #1000;
                sda_pullup = 1;  // Release
            end
        end
    end
    
    // Timeout
    initial begin
        #1_000_000;  // 1ms timeout
        $display("\n✗ Timeout!");
        $finish;
    end

endmodule

