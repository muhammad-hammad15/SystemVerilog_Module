`timescale 1ns/1ps

module memory_model (
    input  logic        rd_strobe,
    input  logic [15:0] rd_addr,
    output wire  [46:0] rd_data,
    input  logic        wr_strobe,
    input  logic [15:0] wr_addr,
    input  logic [46:0] wr_data
);
    // Four banks, each containing 16384 words of 47 bits.
    logic [46:0] mem [0:3][0:16383];

    // Address bits 15:14 select the bank and bits 13:0 select the word.
    // The write port stores data whenever a valid write input changes.
    always @(wr_strobe or wr_addr or wr_data) begin
        if (wr_strobe)
            mem[wr_addr[15:14]][wr_addr[13:0]] = wr_data;
    end

    // The independent read port returns the selected word after 5 ns.
    // When the read strobe is low, the output is invalid (X).
    assign #5 rd_data = rd_strobe ? mem[rd_addr[15:14]][rd_addr[13:0]] : 47'bx;
endmodule
