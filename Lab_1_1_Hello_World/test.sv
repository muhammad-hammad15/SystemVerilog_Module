`timescale 1ns/1ps

module test;
    // A task prints the greeting and the current simulation time.
    task automatic greeting();
        $display("[%0t] My First SystemVerilog Program", $realtime());
    endtask

    initial begin
        // Display time in nanoseconds with three decimal places.
        $timeformat(-9, 3, " ns", 0);
        #10;
        greeting();
        $display("PASS: Greeting task completed");
        $finish;
    end
endmodule
