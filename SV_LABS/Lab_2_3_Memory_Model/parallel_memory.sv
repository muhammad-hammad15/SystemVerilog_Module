`timescale 1ns/1ps

module parallel_memory (
    input  logic [3:0] rd_strobe,
    input  logic [3:0][13:0] rd_addr,
    output wire  [3:0][46:0] rd_data,
    input  logic [3:0] wr_strobe,
    input  logic [3:0][13:0] wr_addr,
    input  logic [3:0][46:0] wr_data
);
    // Each lane accesses its own bank; the lane index supplies address bits 15:14.
    // This extension demonstrates parallel bank access without changing memory_model.
    logic [46:0] mem [0:3][0:16383];

    for (genvar bank = 0; bank < 4; bank++) begin : g_bank
        // Independent writes can take place in all four banks at the same time.
        always @(wr_strobe[bank] or wr_addr[bank] or wr_data[bank]) begin
            if (wr_strobe[bank])
                mem[bank][wr_addr[bank]] = wr_data[bank];
        end

        // Each bank has its own independent delayed read port.
        assign #5 rd_data[bank] = rd_strobe[bank] ?
            mem[bank][rd_addr[bank]] : 47'bx;
    end
endmodule
