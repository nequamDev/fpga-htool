`timescale 1ns/1ps

module adc_stream_tb;
    reg clk;
    reg rst_n;
    reg enable;
    wire [15:0] tdata;
    wire        tvalid;
    reg         tready;

    adc_stream dut (
        .clk(clk),
        .rst_n(rst_n),
        .enable(enable),
        .m_axis_tdata(tdata),
        .m_axis_tvalid(tvalid),
        .m_axis_tready(tready)
    );

    // 100 MHz clock
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    integer i;

    initial begin
        $dumpfile("build/adc_stream_tb.vcd");
        $dumpvars(0, adc_stream_tb);

        rst_n  = 1'b0;
        enable = 1'b0;
        tready = 1'b0;
        repeat (5) @(posedge clk);
        rst_n  = 1'b1;
        enable = 1'b1;

        // Apply backpressure pattern: accept 3 cycles, stall 2 cycles
        for (i = 0; i < 100; i = i + 1) begin
            @(posedge clk);
            if ((i % 5) < 3) begin
                tready <= 1'b1;
            end else begin
                tready <= 1'b0;
            end
        end

        // Finish with ready asserted to drain
        tready <= 1'b1;
        repeat (10) @(posedge clk);

        // Basic checks
        if (!tvalid) begin
            $display("[ERROR] tvalid not asserted when enabled");
            $finish_and_return(1);
        end

        $display("[OK] adc_stream produced data with backpressure");
        $finish;
    end
endmodule


