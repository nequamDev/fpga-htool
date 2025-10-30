// Testbench for Heart Rate Processor

`timescale 1ns / 1ps

module tb_hr_processor;

    // Parameters
    parameter CLK_FREQ = 10_000_000;  // 10MHz for simulation
    parameter SAMPLE_RATE = 100;
    parameter CLK_PERIOD = 100;  // 10MHz = 100ns
    
    // Signals
    reg         clk;
    reg         rst_n;
    reg [17:0]  red_data;
    reg [17:0]  ir_data;
    reg         data_valid;
    wire [7:0]  heart_rate;
    wire [7:0]  spo2;
    wire        hr_valid;
    wire [1:0]  status;
    
    // Instantiate HR processor
    hr_processor #(
        .CLK_FREQ(CLK_FREQ),
        .SAMPLE_RATE(SAMPLE_RATE)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .red_data(red_data),
        .ir_data(ir_data),
        .data_valid(data_valid),
        .heart_rate(heart_rate),
        .spo2(spo2),
        .hr_valid(hr_valid),
        .status(status)
    );
    
    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // Simulated PPG signal generation
    real pi = 3.14159265359;
    real time_sec;
    real hr_sim = 72.0;  // Simulated heart rate (BPM)
    real freq = hr_sim / 60.0;  // Heart rate in Hz
    real amplitude = 50000.0;
    real dc_offset = 100000.0;
    integer sample_count;
    
    task send_sample;
        input real t;
        real signal_value;
        begin
            // Generate sinusoidal PPG signal
            signal_value = dc_offset + amplitude * $sin(2.0 * pi * freq * t);
            
            // Add some noise
            signal_value = signal_value + ($random % 1000);
            
            // Clamp to 18-bit range
            if (signal_value < 0) signal_value = 0;
            if (signal_value > 262143) signal_value = 262143;
            
            ir_data = signal_value;
            red_data = signal_value * 0.8;  // RED typically lower amplitude
            
            @(posedge clk);
            data_valid = 1;
            @(posedge clk);
            data_valid = 0;
        end
    endtask
    
    // Status string
    function [80*8-1:0] status_str;
        input [1:0] s;
        begin
            case (s)
                2'd0: status_str = "Good";
                2'd1: status_str = "Finger Off";
                2'd2: status_str = "Calculating";
                2'd3: status_str = "Error";
            endcase
        end
    endfunction
    
    // Test sequence
    initial begin
        $dumpfile("tb_hr_processor.vcd");
        $dumpvars(0, tb_hr_processor);
        
        // Initialize
        rst_n = 0;
        red_data = 0;
        ir_data = 0;
        data_valid = 0;
        sample_count = 0;
        time_sec = 0.0;
        
        #200;
        rst_n = 1;
        #200;
        
        $display("=== Heart Rate Processor Testbench ===");
        $display("Simulating HR: %.0f BPM", hr_sim);
        $display("\nTime\t\tSample\tHR(BPM)\tSpO2(%%)\tStatus");
        $display("----\t\t------\t-------\t-------\t------");
        
        // Send samples at 100Hz (10ms intervals)
        repeat (500) begin  // 5 seconds of data
            send_sample(time_sec);
            time_sec = time_sec + 0.01;  // 10ms
            sample_count = sample_count + 1;
            
            // Print status every 100 samples (1 second)
            if (sample_count % 100 == 0) begin
                $display("%t\t%4d\t%3d\t%3d%%\t%s", 
                         $time, sample_count, heart_rate, spo2, status_str(status));
                
                // Check if we got a valid heart rate
                if (hr_valid) begin
                    $display("  -> Heart rate detected: %d BPM", heart_rate);
                    
                    // Verify it's close to simulated value
                    if (heart_rate > hr_sim - 10 && heart_rate < hr_sim + 10) begin
                        $display("  ✓ Heart rate within expected range");
                    end else begin
                        $display("  ✗ Heart rate outside expected range");
                    end
                end
            end
            
            // Wait for next sample time (10ms at 10MHz = 100,000 cycles)
            repeat (1000) @(posedge clk);
        end
        
        $display("\n=== Test Complete ===");
        $display("Final HR: %d BPM", heart_rate);
        $display("Final SpO2: %d%%", spo2);
        
        #10000;
        $finish;
    end
    
    // Timeout
    initial begin
        #100_000_000;  // 100ms timeout
        $display("\n✗ Timeout!");
        $finish;
    end

endmodule

