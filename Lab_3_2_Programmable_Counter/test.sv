`timescale 1ns/1ps

module test;
    logic clock = 0;
    logic [2:0] mode;
    logic load, up_down, enable, reset;
    logic [31:0] din, sat_count;
    wire timer_event;
    wire [31:0] count;
    int checks = 0;

    counter dut (.*);
    always #5 clock = ~clock;

    // Drive controls on the falling edge and sample after the rising edge.
    task automatic cycle_check(
        input logic rst_i, load_i, enable_i, up_i,
        input logic [2:0] mode_i,
        input logic [31:0] data_i, sat_i, expected_count,
        input logic expected_event
    );
        @(negedge clock);
        reset = rst_i;
        load = load_i;
        enable = enable_i;
        up_down = up_i;
        mode = mode_i;
        din = data_i;
        sat_count = sat_i;
        @(posedge clock);
        #1;
        if (count !== expected_count || timer_event !== expected_event)
            $fatal(1, "mode=%0d up=%b count=%h expected=%h event=%b expected=%b",
                   mode, up_down, count, expected_count, timer_event, expected_event);
        checks++;
    endtask

    initial begin
        reset = 1;
        load = 0;
        enable = 0;
        up_down = 0;
        mode = 0;
        din = 0;
        sat_count = '1;
        cycle_check(1, 0, 0, 0, 0, 0, 100, 0, 0);

        // Check both directions and the step size for every mode.
        for (int m = 0; m < 8; m++) begin
            cycle_check(0, 1, 0, 1, 3'(m), 100, 1000, 100, 0);
            cycle_check(0, 0, 1, 1, 3'(m), 0, 1000, 100+(m+1), 0);
            cycle_check(0, 0, 1, 1, 3'(m), 0, 1000, 100+2*(m+1), 0);
            cycle_check(0, 0, 1, 0, 3'(m), 0, 1000, 100+(m+1), 0);
            cycle_check(0, 0, 1, 0, 3'(m), 0, 1000, 100, 0);
            cycle_check(0, 0, 0, 0, 3'(m), 0, 1000, 100, 0);
        end

        // Upward exact saturation and repeated enabled cycles at the limit.
        cycle_check(0, 1, 0, 1, 3, 92, 100, 92, 0);
        cycle_check(0, 0, 1, 1, 3, 0, 100, 96, 0);
        cycle_check(0, 0, 1, 1, 3, 0, 100, 100, 1);
        cycle_check(0, 0, 1, 1, 3, 0, 100, 100, 1);
        cycle_check(0, 0, 0, 1, 3, 0, 100, 100, 0);

        // Saturation when the final step would overshoot the selected limit.
        cycle_check(0, 1, 0, 1, 7, 97, 100, 97, 0);
        cycle_check(0, 0, 1, 1, 7, 0, 100, 100, 1);

        // Exact zero and down-count underflow prevention.
        cycle_check(0, 1, 0, 0, 3, 8, 100, 8, 0);
        cycle_check(0, 0, 1, 0, 3, 0, 100, 4, 0);
        cycle_check(0, 0, 1, 0, 3, 0, 100, 0, 1);
        cycle_check(0, 0, 1, 0, 3, 0, 100, 0, 1);
        cycle_check(0, 1, 0, 0, 7, 3, 100, 3, 0);
        cycle_check(0, 0, 1, 0, 7, 0, 100, 0, 1);

        // A load must not take effect while counting is enabled.
        cycle_check(0, 1, 0, 1, 0, 10, 100, 10, 0);
        cycle_check(0, 1, 1, 1, 0, 50, 100, 11, 0);

        // Verify that the extra arithmetic bit prevents wrap near 2^32.
        cycle_check(0, 1, 0, 1, 7, 32'hfffffffc, 32'hffffffff, 32'hfffffffc, 0);
        cycle_check(0, 0, 1, 1, 7, 0, 32'hffffffff, 32'hffffffff, 1);

        // Changing mode while running changes the step on the next edge.
        cycle_check(0, 1, 0, 1, 0, 20, 100, 20, 0);
        cycle_check(0, 0, 1, 1, 0, 0, 100, 21, 0);
        cycle_check(0, 0, 1, 1, 7, 0, 100, 29, 0);
        cycle_check(1, 1, 1, 1, 7, 123, 100, 0, 0);
        $display("PASS: Programmable counter checks=%0d", checks);
        $finish;
    end
endmodule
