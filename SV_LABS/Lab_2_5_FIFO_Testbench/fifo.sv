`timescale 1ns/1ps

module fifo #(parameter DW = 32, AW = 9, RS = 512) (
    input  logic          clk, rst,
    input  logic [DW-1:0] din,
    input  logic          pop, push,
    output logic [DW-1:0] dout,
    output wire           empty, full,
    input  logic          dump
);
    // Correct the supplied packed memory width to DW bits per entry.
    logic [DW-1:0] mem [0:RS-1];
    logic [AW-1:0] wr_ptr, rd_ptr;
    logic [AW:0] cnt;
    wire valid_rd, valid_wr;

    // Preserve the early-empty indication from the supplied RTL.
    assign full = (cnt == RS);
    assign empty = (cnt == 0) || (pop && cnt == 1);
    assign valid_rd = pop;
    assign valid_wr = push;

    // Print all FIFO storage locations when requested.
    task automatic shmem();
        $write("MEMDUMP:@@%0d ", $time);
        for (int i = 0; i < RS; i++)
            $write("%0d:%0h, ", i, mem[i]);
        $write("\n");
    endtask

    always @(dump)
        if (dump === 1'b1)
            shmem();

    // Advance the write pointer and store the input word on a push.
    always @(posedge clk) begin
        if (rst)
            wr_ptr <= '0;
        else if (valid_wr)
            wr_ptr <= wr_ptr + 1'b1;
        if (valid_wr)
            mem[wr_ptr] <= din;
    end

    // The current front word is available while pop is asserted.
    always @* begin
        dout = pop ? mem[rd_ptr] : 'x;
    end

    always @(posedge clk) begin
        if (rst)
            rd_ptr <= '0;
        else if (valid_rd)
            rd_ptr <= rd_ptr + 1'b1;
    end

    // A simultaneous push and pop does not change the occupancy.
    always @(posedge clk) begin
        if (rst)
            cnt <= '0;
        else if (pop && !push)
            cnt <= cnt - 1'b1;
        else if (push && !pop)
            cnt <= cnt + 1'b1;
    end
endmodule
