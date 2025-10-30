// Simple ADC-to-AXI Stream source
// Generates 16-bit samples (can be replaced with real ADC capture)
// AXI-Stream: tdata[15:0], tvalid, tready
`timescale 1ns/1ps

module adc_stream (
    input  wire        clk,
    input  wire        rst_n,
    // Control
    input  wire        enable,
    // AXI-Stream out
    output reg  [15:0] m_axis_tdata,
    output reg         m_axis_tvalid,
    input  wire        m_axis_tready
);

    // Simple sample generator (ramp)
    reg [15:0] sample_counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_counter <= 16'd0;
        end else if (enable && m_axis_tready) begin
            sample_counter <= sample_counter + 16'd1;
        end
    end

    // Stream interface logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m_axis_tdata  <= 16'd0;
            m_axis_tvalid <= 1'b0;
        end else begin
            // Valid whenever enabled; data updates when accepted
            m_axis_tvalid <= enable;
            if (enable && m_axis_tready) begin
                m_axis_tdata <= sample_counter;
            end
        end
    end

endmodule


