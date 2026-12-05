`timescale 1ns/1ps

module test;
    logic clk = 0;
    logic reset, load, up_down, enable;
    logic [31:0] din;
    wire [31:0] count;
    logic [31:0] expected;
    int checks = 0;
    bit checking = 0;

    updown_ctr dut (.clk(clk), .reset(reset), .load(load), .up(up_down),
                    .enable(enable), .din(din), .count(count));
    always #5 clk = ~clk;

    // Assert reset for exactly three rising clock edges.
    task automatic reset_ctr();
        @(negedge clk);
        reset = 1;
        load = 0;
        enable = 0;
        checking = 1;
        repeat (3) @(posedge clk);
        @(negedge clk);
        reset = 0;
    endtask

    // Use a different argument name so that the module signal din is not hidden.
    task automatic ld_data(input logic [31:0] value);
        @(negedge clk);
        din = value;
        load = 1;
        @(negedge clk);
        load = 0;
    endtask

    task automatic count_up();
        @(negedge clk);
        up_down = 1;
    endtask

    task automatic count_dn();
        @(negedge clk);
        up_down = 0;
    endtask

    task automatic start();
        @(negedge clk);
        enable = 1;
    endtask

    task automatic stop();
        @(negedge clk);
        enable = 0;
    endtask

    task automatic check_count(input logic [31:0] value);
        if (count !== value)
            $fatal(1, "Directed check failed: expected=%h actual=%h", value, count);
        $display("Count=%0d (0x%08h)", count, count);
    endtask

    // Calculate the expected result on every clock and compare after NBA.
    always @(posedge clk) begin
        if (checking) begin
            if (reset)
                expected = 0;
            else if (load)
                expected = din;
            else if (enable)
                expected = up_down ? expected + 32'd1 : expected - 32'd1;
            #1;
            if (count !== expected)
                $fatal(1, "Counter mismatch expected=%h actual=%h", expected, count);
            checks++;
        end
    end

    initial begin
        reset = 0;
        load = 0;
        enable = 0;
        up_down = 0;
        din = 0;
        reset_ctr();
        check_count(0);

        // Reproduce the lab's example: load 500 and count until above 700.
        ld_data(500);
        check_count(500);
        count_up();
        start();
        do begin
            @(posedge clk);
            #2;
        end while (count <= 700);
        stop();
        check_count(701);

        // Confirm that disabling the counter holds its current value.
        repeat (4) @(posedge clk);
        #2;
        check_count(701);

        // Count down for five cycles using the additional direction task.
        count_dn();
        start();
        repeat (5) @(posedge clk);
        #2;
        stop();
        check_count(696);

        // Verify wraparound at both ends of the 32-bit counter range.
        ld_data(32'hffffffff);
        count_up();
        start();
        @(posedge clk);
        #2;
        stop();
        check_count(0);
        count_dn();
        start();
        @(posedge clk);
        #2;
        stop();
        check_count(32'hffffffff);

        // In this lab, load takes priority even when enable is high.
        count_up();
        start();
        ld_data(32'd1234);
        check_count(1234);
        stop();
        check_count(1235);
        reset_ctr();
        check_count(0);
        $display("PASS: Up/down counter checked on %0d clock edges", checks);
        $finish;
    end

    // Stop a faulty counter from causing the example loop to run forever.
    initial begin
        #100000;
        $fatal(1, "Testbench timeout");
    end
endmodule
