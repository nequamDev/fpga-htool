// Simple parameterizable AXI-Stream FIFO
// Single clock, synchronous reset active-low
`timescale 1ns/1ps

module axis_fifo #(
    parameter DATA_WIDTH = 16,
    parameter DEPTH = 256 // entries, power-of-two recommended
)(
    input  wire                    clk,
    input  wire                    rst_n,

    // Slave AXI-Stream input
    input  wire [DATA_WIDTH-1:0]   s_axis_tdata,
    input  wire                    s_axis_tvalid,
    output wire                    s_axis_tready,

    // Master AXI-Stream output
    output wire [DATA_WIDTH-1:0]   m_axis_tdata,
    output wire                    m_axis_tvalid,
    input  wire                    m_axis_tready
);

    localparam PTR_WIDTH = $clog2(DEPTH);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg [PTR_WIDTH:0]    wr_ptr; // one extra bit to detect full/empty
    reg [PTR_WIDTH:0]    rd_ptr;

    wire                  fifo_empty = (wr_ptr == rd_ptr);
    wire                  fifo_full  = (wr_ptr[PTR_WIDTH] != rd_ptr[PTR_WIDTH]) &&
                                       (wr_ptr[PTR_WIDTH-1:0] == rd_ptr[PTR_WIDTH-1:0]);

    assign s_axis_tready = !fifo_full;
    assign m_axis_tvalid = !fifo_empty;

    // Read data combinationally from current rd_ptr
    assign m_axis_tdata = mem[rd_ptr[PTR_WIDTH-1:0]];

    // Write
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= { (PTR_WIDTH+1){1'b0} };
        end else begin
            if (s_axis_tvalid && s_axis_tready) begin
                mem[wr_ptr[PTR_WIDTH-1:0]] <= s_axis_tdata;
                wr_ptr <= wr_ptr + 1'b1;
            end
        end
    end

    // Read
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_ptr <= { (PTR_WIDTH+1){1'b0} };
        end else begin
            if (m_axis_tvalid && m_axis_tready) begin
                rd_ptr <= rd_ptr + 1'b1;
            end
        end
    end

endmodule


