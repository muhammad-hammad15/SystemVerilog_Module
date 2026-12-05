`timescale 1ns/10ps

module testbench;
    logic [7:0] data;
    logic [2:0] amt;
    logic [7:0] out;
    logic [31:0] data32;
    logic [5:0] amt32;
    logic [31:0] out32;
    int checked8 = 0;
    int checked32 = 0;
    int invalid_checked32 = 0;
    logic [31:0] patterns[0:5];

    barrel_shifter_8bit dut (.*);
    barrel_shifter_32bit dut32 (.data(data32), .amt(amt32), .out(out32));

    // Independent reference calculation using a source index for each output bit.
    task automatic check8(input logic [7:0] value, input logic [2:0] shift);
        logic [7:0] expected;
        data = value;
        amt = shift;
        for (int i = 0; i < 8; i++)
            expected[i] = value[(i+int'(shift)) % 8];
        #1;
        if (out !== expected)
            $fatal(1, "8-bit mismatch: data=%h amt=%0d expected=%h out=%h", data, amt, expected, out);
        checked8++;
    endtask

    task automatic check32(input logic [31:0] value, input logic [5:0] shift);
        logic [31:0] expected;
        data32 = value;
        amt32 = shift;
        for (int i = 0; i < 32; i++)
            expected[i] = value[(i+int'(shift)) % 32];
        #1;
        if (out32 !== expected)
            $fatal(1, "32-bit mismatch: data=%h amt=%0d expected=%h out=%h", data32, amt32, expected, out32);
        checked32++;
    endtask

    initial begin
        data = 0;
        amt = 0;
        data32 = 0;
        amt32 = 0;

        // Exhaust all 256 possible 8-bit values and all eight amounts.
        for (int value = 0; value < 256; value++)
            for (int shift = 0; shift < 8; shift++)
                check8(8'(value), 3'(shift));

        // Exercise common corner patterns at every legal 32-bit rotation amount.
        patterns[0] = 32'h00000000;
        patterns[1] = 32'hffffffff;
        patterns[2] = 32'haaaaaaaa;
        patterns[3] = 32'h55555555;
        patterns[4] = 32'h80000001;
        patterns[5] = 32'h01234567;
        foreach (patterns[i])
            for (int shift = 0; shift <= 32; shift++)
                check32(patterns[i], 6'(shift));

        // Walking ones and zeros check the route of each individual bit.
        for (int bit_index = 0; bit_index < 32; bit_index++) begin
            for (int shift = 0; shift <= 32; shift++) begin
                check32(32'h1 << bit_index, 6'(shift));
                check32(~(32'h1 << bit_index), 6'(shift));
            end
        end

        // Test 1000 random data words at every legal amount.
        repeat (1000) begin
            logic [31:0] random_data;
            random_data = $urandom();
            for (int shift = 0; shift <= 32; shift++)
                check32(random_data, 6'(shift));
        end

        // Values 33 through 63 are outside the specified legal range.
        data32 = 32'h12345678;
        for (int shift = 33; shift < 64; shift++) begin
            amt32 = 6'(shift);
            #1;
            if (out32 !== 32'bx)
                $fatal(1, "Invalid rotation amount did not produce X");
            invalid_checked32++;
        end

        $display("PASS: 8-bit exhaustive checks=%0d", checked8);
        $display("PASS: 32-bit directed/random checks=%0d invalid checks=%0d", checked32, invalid_checked32);
        $finish;
    end
endmodule
