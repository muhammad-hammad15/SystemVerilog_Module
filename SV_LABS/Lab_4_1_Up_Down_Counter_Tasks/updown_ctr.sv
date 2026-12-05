`timescale 1ns/1ps

module updown_ctr (
    input logic clk, reset, load, up, enable,
    input logic [31:0] din,
    output logic [31:0] count
);
    // Preserve the priority and arithmetic of the RTL given in the lab.
    always @(posedge clk) begin
        if (reset)
            count <= 32'd0;
        else if (load)
            count <= din;
        else if (enable && up)
            count <= count + 32'b1;
        else if (enable && !up)
            count <= count - 32'b1;
    end
endmodule
