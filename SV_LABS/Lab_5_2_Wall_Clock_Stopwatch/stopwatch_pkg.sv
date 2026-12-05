`timescale 1ms/1us

package stopwatch_pkg;
    import wallclock_pkg::*;

    // Inheritance preserves the original wall clock while adding a stopwatch.
    class WallclockStopwatch extends Wallclock;
        bit running;
        int unsigned elapsed_seconds;
        int unsigned lap_seconds;
        int unsigned lap_count;
        int unsigned lap_times[$];

        function new(input int unsigned h = 0,
                     input int unsigned m = 0,
                     input int unsigned s = 0);
            super.new(h, m, s);
            reset_stopwatch();
        endfunction

        // The wall clock always advances, even when the stopwatch is stopped.
        virtual function void count_ticks();
            super.count_ticks();
            if (running) begin
                elapsed_seconds++;
                lap_seconds++;
            end
        endfunction

        // Start or resume without losing previous elapsed time.
        function void start();
            running = 1;
        endfunction

        function void stop();
            running = 0;
        endfunction

        // Record the duration of the current lap and start a fresh lap timer.
        function void lap();
            if (running) begin
                lap_times.push_back(lap_seconds);
                lap_count++;
                $display("Lap %0d: %s", lap_count, format_duration(lap_seconds));
                lap_seconds = 0;
            end
        endfunction

        // Reset only the stopwatch, leaving the wall clock unchanged.
        function void reset_stopwatch();
            running = 0;
            elapsed_seconds = 0;
            lap_seconds = 0;
            lap_count = 0;
            lap_times.delete();
        endfunction

        function string format_duration(input int unsigned duration);
            int unsigned h, m, s;
            h = duration / 3600;
            m = (duration % 3600) / 60;
            s = duration % 60;
            return $sformatf("%02d:%02d:%02d", h, m, s);
        endfunction

        function void display_stopwatch();
            $display("Stopwatch: %s, current lap: %s, completed laps: %0d, running=%0b",
                     format_duration(elapsed_seconds), format_duration(lap_seconds),
                     lap_count, running);
        endfunction
    endclass
endpackage
