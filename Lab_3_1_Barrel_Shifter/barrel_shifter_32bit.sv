`timescale 1ns/10ps

module barrel_shifter_32bit (
    input logic [31:0] data,
    input logic [5:0] amt,
    output logic [31:0] out
);
    // A six-bit amount is needed to represent the value 32 explicitly.
    always_comb begin
        if (amt == 0 || amt == 32)
            out = data;
        else if (amt < 32)
            out = (data >> amt) | (data << (32-amt));
        else
            out = 'x;
    end
endmodule
