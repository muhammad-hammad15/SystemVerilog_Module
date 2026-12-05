`timescale 1ns/1ps

module test;
    logic rd_strobe, wr_strobe;
    logic [15:0] rd_addr, wr_addr;
    logic [46:0] wr_data;
    wire [46:0] rd_data;
    logic [46:0] patterns[0:7];
    logic [15:0] addresses[0:7];

    memory_model dut (.*);

    logic [3:0] bank_rd_strobe, bank_wr_strobe;
    logic [3:0][13:0] bank_rd_addr, bank_wr_addr;
    logic [3:0][46:0] bank_wr_data;
    wire [3:0][46:0] bank_rd_data;

    // Separate instance for the four-bank parallel-access extension.
    parallel_memory parallel_dut (
        .rd_strobe(bank_rd_strobe), .rd_addr(bank_rd_addr),
        .rd_data(bank_rd_data), .wr_strobe(bank_wr_strobe),
        .wr_addr(bank_wr_addr), .wr_data(bank_wr_data)
    );

    task automatic check_parallel_banks();
        // The same row number in different banks must hold independent values.
        for (int b = 0; b < 4; b++) begin
            bank_wr_addr[b] = 14'h0123;
            bank_rd_addr[b] = 14'h0123;
            bank_wr_data[b] = 47'h1000 + 47'(b);
        end
        #1;
        bank_wr_strobe = 4'b1111;
        #1;
        bank_wr_strobe = 0;
        bank_rd_strobe = 4'b1111;
        #4;
        if (bank_rd_data !== 'x)
            $fatal(1, "Parallel read returned data before 5 ns");
        #1.001;
        for (int b = 0; b < 4; b++) begin
            if (bank_rd_data[b] !== bank_wr_data[b])
                $fatal(1, "Parallel bank %0d mismatch", b);
            $display("Parallel bank %0d: data=%h", b, bank_rd_data[b]);
        end
        bank_rd_strobe = 0;
        #6;
    endtask

    task automatic write_word(input logic [15:0] addr, input logic [46:0] data);
        // Set address and data before asserting the write strobe.
        wr_addr = addr;
        wr_data = data;
        #1;
        wr_strobe = 1;
        #1;
        wr_strobe = 0;
        #1;
    endtask

    task automatic check_read(input logic [15:0] addr, input logic [46:0] expected);
        rd_addr = addr;
        #1;
        rd_strobe = 1;
        // The old invalid output must still be present before 5 ns.
        #4;
        if (rd_data !== 47'bx)
            $fatal(1, "Read data appeared before 5 ns at address %h", addr);
        #1.001;
        if (rd_data !== expected)
            $fatal(1, "Read mismatch addr=%h expected=%h got=%h", addr, expected, rd_data);
        $display("Read addr=%h data=%h", addr, rd_data);
        rd_strobe = 0;
        #6;
    endtask

    initial begin
        bank_rd_strobe = 0;
        bank_wr_strobe = 0;
        bank_rd_addr = '0;
        bank_wr_addr = '0;
        bank_wr_data = '0;
        rd_strobe = 0;
        wr_strobe = 0;
        rd_addr = 0;
        wr_addr = 0;
        wr_data = 0;
        #6;

        // Exercise the first and last addresses of all four banks.
        for (int bank = 0; bank < 4; bank++) begin
            addresses[2*bank]   = 16'(bank*16384);
            addresses[2*bank+1] = 16'(bank*16384+16383);
        end
        foreach (addresses[i]) begin
            patterns[i] = 47'h400000000000 + 47'(i+1);
            write_word(addresses[i], patterns[i]);
        end
        foreach (addresses[i])
            check_read(addresses[i], patterns[i]);

        // Read bank 0 while writing bank 3 through the other port.
        rd_addr = addresses[0];
        wr_addr = addresses[7];
        wr_data = 47'h123456789abc;
        #1;
        rd_strobe = 1;
        wr_strobe = 1;
        #1;
        wr_strobe = 0;
        #4.001;
        if (rd_data !== patterns[0])
            $fatal(1, "Parallel read/write check failed");
        rd_strobe = 0;
        #6;
        check_read(addresses[7], 47'h123456789abc);
        check_read(addresses[0], patterns[0]);

        // Changing the address while the read strobe stays high starts a new read.
        rd_addr = addresses[0];
        rd_strobe = 1;
        #5.001;
        rd_addr = addresses[2];
        #4;
        if (rd_data !== patterns[0])
            $fatal(1, "Read address changed output too early");
        #1.001;
        if (rd_data !== patterns[2])
            $fatal(1, "Read address change check failed");
        rd_strobe = 0;
        #6;

        // Address and data changes with write strobe low must not modify memory.
        wr_addr = addresses[0];
        wr_data = '1;
        #2;
        check_read(addresses[0], patterns[0]);

        // Write two words while keeping the write strobe high.
        wr_addr = 16'h0100;
        wr_data = 47'h111;
        #1;
        wr_strobe = 1;
        #1;
        wr_addr = 16'h4100;
        wr_data = 47'h222;
        #1;
        wr_strobe = 0;
        check_read(16'h0100, 47'h111);
        check_read(16'h4100, 47'h222);
        check_parallel_banks();
        $display("PASS: Four banks, address mapping, strobe behavior, parallel access and read delay");
        $finish;
    end
endmodule
