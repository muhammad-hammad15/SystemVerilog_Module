`timescale 1ms/1us

module test;
    // Use 1 ms ticks as requested in the text; TICK_MS=1000 reproduces #500.
    parameter int TICK_MS = 1;
    int unsigned tick_ms_accum = 0;
    event second_tick;
    import wallclock_pkg::*;
    logic time_tick = 0;
    Wallclock clock;

    // Toggle each half-period; count complete periods in the falling-edge block.
    always #(TICK_MS * 0.5) time_tick = ~time_tick;

    // Count complete periods: the first falling edge occurs after one full period.
    always @(negedge time_tick) begin
        tick_ms_accum += TICK_MS;
        if (tick_ms_accum == 1000) begin
            tick_ms_accum = 0;
            clock.count_ticks();
            clock.display_time();
            -> second_tick;
        end
    end

    task automatic expect_time(input string expected);
        // Sample after the clock object's update has completed.
        #0.001;
        if (clock.current_time() != expected)
            $fatal(1, "Expected %s, got %s", expected, clock.current_time());
    endtask

    initial begin
        if (TICK_MS <= 0 || TICK_MS > 1000)
            $fatal(1, "TICK_MS must be between 1 and 1000");
        if (1000 % TICK_MS != 0)
            $fatal(1, "TICK_MS must divide 1000 exactly");
        clock = new(23, 59, 57);
        clock.display_time();
        expect_time("23:59:57");
        @(second_tick);
        expect_time("23:59:58");
        @(second_tick);
        expect_time("23:59:59");
        @(second_tick);
        expect_time("00:00:00");
        @(second_tick);
        expect_time("00:00:01");

        // Check an ordinary minute rollover and a non-midnight hour rollover.
        @(posedge time_tick);
        clock = new(12, 34, 59);
        @(second_tick);
        expect_time("12:35:00");
        @(posedge time_tick);
        clock = new(12, 59, 59);
        @(second_tick);
        expect_time("13:00:00");

        $display("PASS: Wall clock seconds, minutes, hours and midnight rollover");
        $finish;
    end
endmodule
