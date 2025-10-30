// Minimal top-level stub to enable iVerilog flow
module top_stub (
    input  wire        clk,
    input  wire        rst_n,
    output wire [15:0] sample_out
);

    reg [15:0] sample_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_reg <= 16'd0;
        end else begin
            sample_reg <= sample_reg + 16'd1;
        end
    end

    assign sample_out = sample_reg;

endmodule


