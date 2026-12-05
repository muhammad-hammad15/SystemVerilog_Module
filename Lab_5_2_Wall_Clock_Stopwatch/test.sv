`timescale 1ms/1us

module test;
    // Use 1 ms ticks as requested in the text; TICK_MS=1000 reproduces #500.
    parameter int TICK_MS = 1;
    int unsigned tick_ms_accum = 0;
    event second_tick;
    import wallclock_pkg::*;
    import stopwatch_pkg::*;
    logic time_tick = 0;
    WallclockStopwatch clock;
    Wallclock base_handle;

    always #(TICK_MS * 0.5) time_tick = ~time_tick;

    // The base handle calls the overridden method once per elapsed second.
    // Count complete periods: the first falling edge occurs after one full period.
    always @(negedge time_tick) begin
        tick_ms_accum += TICK_MS;
        if (tick_ms_accum == 1000) begin
            tick_ms_accum = 0;
            base_handle.count_ticks();
            -> second_tick;
        end
    end

    task automatic wait_ticks(input int n);
        repeat (n) @(second_tick);
        // Allow the class method to complete before checking its data.
        #0.001;
    endtask

    task automatic check_state(input string expected_time,
                               input int unsigned elapsed, current_lap, laps);
        if (clock.current_time() != expected_time ||
            clock.elapsed_seconds != elapsed || clock.lap_seconds != current_lap ||
            clock.lap_count != laps || clock.lap_times.size() != laps)
            $fatal(1, "Expected wall=%s elapsed=%0d lap=%0d laps=%0d; got wall=%s elapsed=%0d lap=%0d laps=%0d",
                   expected_time, elapsed, current_lap, laps, clock.current_time(),
                   clock.elapsed_seconds, clock.lap_seconds, clock.lap_count);
        clock.display_time();
        clock.display_stopwatch();
    endtask

    initial begin
        if (TICK_MS <= 0 || TICK_MS > 1000)
            $fatal(1, "TICK_MS must be between 1 and 1000");
        if (1000 % TICK_MS != 0)
            $fatal(1, "TICK_MS must divide 1000 exactly");
        clock = new(23, 59, 55);
        base_handle = clock;
        check_state("23:59:55", 0, 0, 0);

        // A stopped stopwatch must not prevent the wall clock from advancing.
        wait_ticks(2);
        check_state("23:59:57", 0, 0, 0);
        clock.start();
        wait_ticks(3);
        check_state("00:00:00", 3, 3, 0);
        clock.lap();
        check_state("00:00:00", 3, 0, 1);
        if (clock.lap_times[0] != 3)
            $fatal(1, "Lap 1 duration mismatch");

        wait_ticks(2);
        clock.lap();
        check_state("00:00:02", 5, 0, 2);
        if (clock.lap_times[1] != 2)
            $fatal(1, "Lap 2 duration mismatch");

        // Stop during an unfinished lap, then resume the same lap.
        wait_ticks(1);
        clock.stop();
        wait_ticks(4);
        clock.lap();
        check_state("00:00:07", 6, 1, 2);
        clock.start();
        wait_ticks(2);
        check_state("00:00:09", 8, 3, 2);
        clock.lap();
        if (clock.lap_times[2] != 3)
            $fatal(1, "Lap 3 duration mismatch");
        check_state("00:00:09", 8, 0, 3);

        clock.stop();
        clock.reset_stopwatch();
        check_state("00:00:09", 0, 0, 0);
        wait_ticks(1);
        check_state("00:00:10", 0, 0, 0);
        if (clock.format_duration(3661) != "01:01:01")
            $fatal(1, "Stopwatch duration formatting mismatch");

        $display("PASS: Wall clock, stopwatch start/stop/resume, lap timer, lap history and reset");
        $finish;
    end
endmodule
