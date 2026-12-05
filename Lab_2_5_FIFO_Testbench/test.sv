`timescale 1ns/1ps

module test;
    parameter DW = 32;
    parameter AW = 9;
    parameter RS = 512;
    logic clk = 0;
    logic rst, dump, pop, push;
    logic [31:0] din;
    wire [31:0] dout;
    wire empty, full;
    logic [31:0] refq[$];
    logic [31:0] rd_data, wr_data;
    int writes = 0;
    int reads = 0;

    fifo #(.DW(DW), .AW(AW), .RS(RS)) dut (.*);
    always #5 clk = ~clk;

    // Check the status flags only after signals and the reference queue settle.
    task automatic check_flags();
        if (full !== (refq.size() == RS))
            $fatal(1, "Full flag mismatch, reference size=%0d", refq.size());
        if (empty !== ((refq.size() == 0) || (pop && refq.size() == 1)))
            $fatal(1, "Empty flag mismatch, reference size=%0d", refq.size());
    endtask

    // Reset the FIFO and clear the expected data queue.
    task automatic reset_fifo();
        @(negedge clk);
        rst = 1;
        push = 0;
        pop = 0;
        dump = 0;
        din = 0;
        refq.delete();
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 0;
        #1;
        check_flags();
    endtask

    // Write one word and store the same word in the reference queue.
    task automatic wr(input logic [31:0] wd);
        if (refq.size() >= RS)
            $fatal(1, "Test attempted to write a full FIFO");
        @(negedge clk);
        din = wd;
        push = 1;
        pop = 0;
        @(posedge clk);
        refq.push_back(wd);
        writes++;
        #1;
        check_flags();
        @(negedge clk);
        push = 0;
    endtask

    // Compare the front word before the DUT read pointer advances in NBA.
    task automatic rd(output logic [31:0] rd);
        logic [31:0] expected;
        if (refq.size() == 0)
            $fatal(1, "Test attempted to read an empty FIFO");
        @(negedge clk);
        pop = 1;
        push = 0;
        #1;
        check_flags();
        @(posedge clk);
        rd = dout;
        expected = refq.pop_front();
        reads++;
        if (rd !== expected)
            $fatal(1, "FIFO mismatch: expected=%h actual=%h", expected, rd);
        @(negedge clk);
        pop = 0;
        #1;
        check_flags();
    endtask

    // Check simultaneous push and pop when a word is already in the FIFO.
    task automatic exchange(input logic [31:0] wd);
        logic [31:0] expected;
        if (refq.size() == 0 || refq.size() >= RS)
            $fatal(1, "Exchange requires a nonempty, nonfull FIFO");
        @(negedge clk);
        din = wd;
        push = 1;
        pop = 1;
        @(posedge clk);
        expected = refq.pop_front();
        if (dout !== expected)
            $fatal(1, "Simultaneous transfer mismatch");
        refq.push_back(wd);
        writes++;
        reads++;
        @(negedge clk);
        push = 0;
        pop = 0;
        #1;
        check_flags();
    endtask

    initial begin
        rst = 0;
        dump = 0;
        pop = 0;
        push = 0;
        din = 0;
        wr_data = $urandom();
        reset_fifo();

        // Follow the two-write, two-read sequence in the provided framework.
        repeat ($urandom()%16) @(posedge clk);
        wr_data = 32'h10;
        wr(wr_data);
        wr_data++;
        wr(wr_data);
        repeat ($urandom()%16) @(posedge clk);
        rd(rd_data);
        $display("First FIFO read: %08h (expected 00000010)", rd_data);
        rd(rd_data);
        $display("Second FIFO read: %08h (expected 00000011)", rd_data);

        // Fill and drain the complete 512-word FIFO, including pointer wrap.
        for (int i = 0; i < RS; i++)
            wr(32'h10000000 + i);
        for (int i = 0; i < RS; i++)
            rd(rd_data);

        // Exercise simultaneous operations and random legal transfers.
        wr(32'h12345678);
        exchange(32'h87654321);
        rd(rd_data);
        repeat (1000) begin
            if (refq.size() == 0)
                wr($urandom());
            else if (refq.size() == RS)
                rd(rd_data);
            else if ($urandom_range(1, 0))
                wr($urandom());
            else
                rd(rd_data);
        end
        while (refq.size() != 0)
            rd(rd_data);

        // Reset while data is pending and confirm the FIFO can be reused.
        wr(32'hdeadbeef);
        reset_fifo();
        wr(32'habcdef01);
        rd(rd_data);
        repeat (1000) @(posedge clk);
        $display("PASS: FIFO data and flags checked; writes=%0d reads=%0d", writes, reads);
        $finish;
    end
endmodule
