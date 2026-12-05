`timescale 1ms/1us

package wallclock_pkg;
    class Wallclock;
        int unsigned hours;
        int unsigned minutes;
        int unsigned seconds;

        // Initialize a 24-hour clock, using midnight as the default.
        function new(input int unsigned h = 0,
                     input int unsigned m = 0,
                     input int unsigned s = 0);
            if (h > 23 || m > 59 || s > 59)
                $fatal(1, "Invalid wall-clock time");
            hours = h;
            minutes = m;
            seconds = s;
        endfunction

        // Call this method once per elapsed second.
        virtual function void count_ticks();
            seconds++;
            if (seconds == 60) begin
                seconds = 0;
                minutes++;
                if (minutes == 60) begin
                    minutes = 0;
                    hours++;
                    if (hours == 24)
                        hours = 0;
                end
            end
        endfunction

        function string current_time();
            return $sformatf("%02d:%02d:%02d", hours, minutes, seconds);
        endfunction

        // Print leading zeros so all fields have exactly two digits.
        function void display_time();
            $display("Wall clock: %s", current_time());
        endfunction
    endclass
endpackage
