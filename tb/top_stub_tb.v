`timescale 1ns/1ps

module top_stub_tb;
    reg clk;
    reg rst_n;
    wire [15:0] sample_out;

    top_stub dut (
        .clk(clk),
        .rst_n(rst_n),
        .sample_out(sample_out)
    );

    // Clock generation: 100MHz
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    integer i;

    initial begin
        $dumpfile("build/top_stub_tb.vcd");
        $dumpvars(0, top_stub_tb);
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        // Run for 1000 cycles
        for (i = 0; i < 1000; i = i + 1) begin
            @(posedge clk);
        end

        // Basic check: sample_out should be non-zero after reset
        if (sample_out == 16'd0) begin
            $display("[ERROR] sample_out did not increment");
            $finish_and_return(1);
        end else begin
            $display("[OK] sample_out=%0d", sample_out);
            $finish;
        end
    end
endmodule


