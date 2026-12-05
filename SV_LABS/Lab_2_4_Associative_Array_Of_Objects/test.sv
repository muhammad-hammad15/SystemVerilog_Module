`timescale 1ns/1ps

class myex;
    int a;
    int b;

    // Keep the random generation method from the lab framework.
    function void genex();
        a = $urandom() % 7;
        b = $urandom() % 23;
    endfunction

    task pr();
        $display("a:%0d b:%0d", a, b);
    endtask
endclass

module test;
    initial begin
        myex exArr[myex];
        myex key;
        myex value;
        myex keys[10];

        // Construct separate objects for the associative-array keys and values.
        foreach (keys[i]) begin
            key = new();
            value = new();
            keys[i] = key;
            exArr[key] = value;
        end

        // A class handle is the associative-array index, not an integer.
        // Use the saved handles to visit each entry in a predictable order.
        foreach (keys[i]) begin
            key = keys[i];
            if (!exArr.exists(key))
                $fatal(1, "Missing associative-array entry %0d", i);
            value = exArr[key];
            if (value == null)
                $fatal(1, "Null object at entry %0d", i);
            value.genex();
            if (value.a < 0 || value.a > 6 || value.b < 0 || value.b > 22)
                $fatal(1, "Random value outside the expected range");
            $write("Entry %0d: ", i);
            value.pr();
        end

        if (exArr.num() != 10)
            $fatal(1, "Wrong associative-array size");
        $display("PASS: Constructed and randomized all %0d entries", exArr.num());
        $finish;
    end
endmodule
