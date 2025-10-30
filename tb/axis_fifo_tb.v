`timescale 1ns/1ps

module axis_fifo_tb;
    localparam DW = 16;
    localparam DEPTH = 16;

    reg                 clk;
    reg                 rst_n;

    reg  [DW-1:0]       s_tdata;
    reg                 s_tvalid;
    wire                s_tready;

    wire [DW-1:0]       m_tdata;
    wire                m_tvalid;
    reg                 m_tready;

    axis_fifo #(
        .DATA_WIDTH(DW),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .s_axis_tdata(s_tdata),
        .s_axis_tvalid(s_tvalid),
        .s_axis_tready(s_tready),
        .m_axis_tdata(m_tdata),
        .m_axis_tvalid(m_tvalid),
        .m_axis_tready(m_tready)
    );

    // 100MHz clock
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    integer i;
    integer pushed;
    integer popped;

    reg [DW-1:0] expected;

    initial begin
        $dumpfile("build/axis_fifo_tb.vcd");
        $dumpvars(0, axis_fifo_tb);

        rst_n    = 1'b0;
        s_tdata  = {DW{1'b0}};
        s_tvalid = 1'b0;
        m_tready = 1'b0;
        pushed   = 0;
        popped   = 0;
        expected = 0;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        // Start streaming input data continuously; gate by s_tready
        s_tvalid = 1'b1;
        m_tready = 1'b1;

        for (i = 0; i < 200; i = i + 1) begin
            @(posedge clk);
            // Input side
            if (s_tvalid && s_tready) begin
                s_tdata <= s_tdata + 1'b1;
                pushed = pushed + 1;
            end

            // Apply output backpressure: 4 cycles ready, 2 cycles not ready
            if ((i % 6) < 4) begin
                m_tready <= 1'b1;
            end else begin
                m_tready <= 1'b0;
            end

            // Output check
            if (m_tvalid && m_tready) begin
                if (m_tdata !== expected) begin
                    $display("[ERROR] Data mismatch: got %0d expected %0d at i=%0d", m_tdata, expected, i);
                    $finish_and_return(1);
                end
                expected = expected + 1'b1;
                popped = popped + 1;
            end
        end

        // Drain
        m_tready = 1'b1;
        repeat (20) @(posedge clk);

        if (popped == 0 || popped > pushed) begin
            $display("[ERROR] Invalid push/pop counts: pushed=%0d popped=%0d", pushed, popped);
            $finish_and_return(1);
        end

        $display("[OK] axis_fifo passed. pushed=%0d popped=%0d", pushed, popped);
        $finish;
    end
endmodule


