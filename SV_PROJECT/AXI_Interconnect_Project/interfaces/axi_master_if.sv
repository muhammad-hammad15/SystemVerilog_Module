// Master-facing AXI interface. The master drives requests; the interconnect drives responses and request READY signals.
`timescale 1ns/1ps
interface axi_master_if(input logic ACLK, input logic ARESETn);
  // Write address (AW): command, transaction ID and burst attributes
  logic [3:0] AWID; // Write transaction identifier
  logic [31:0] AWADDR; // Starting write byte address
  logic [3:0] AWLEN; // Write beat count minus one
  logic [1:0] AWBURST; // FIXED, INCR or WRAP encoding
  logic [1:0] AWLOCK; // Write lock attribute
  logic [3:0] AWCACHE; // Write cache attribute
  logic [2:0] AWPROT; // Write protection attribute
  logic AWVALID; // Master presents a valid write command
  logic AWREADY; // Receiver can accept the write command
  // Write data (W): payload, byte enables and final-beat indication
  logic [31:0] WDATA; // 32-bit write payload
  logic [3:0] WSTRB; // One enable bit per data byte
  logic WLAST; // Final write beat of the burst
  logic WVALID; // Write payload is valid
  logic WREADY; // Receiver can accept the write beat
  // Write response (B): transaction ID and completion status
  logic [3:0] BID; // ID of the completed write
  logic [1:0] BRESP; // Write completion status
  logic BVALID; // Write response is valid
  logic BREADY; // Master can accept the write response
  // Read address (AR): command, transaction ID and burst attributes
  logic [3:0] ARID; // Read transaction identifier
  logic [31:0] ARADDR; // Starting read byte address
  logic [3:0] ARLEN; // Read beat count minus one
  logic [1:0] ARBURST; // FIXED, INCR or WRAP encoding
  logic [1:0] ARLOCK; // Read lock attribute
  logic [3:0] ARCACHE; // Read cache attribute
  logic [2:0] ARPROT; // Read protection attribute
  logic ARVALID; // Master presents a valid read command
  logic ARREADY; // Receiver can accept the read command
  // Read data (R): returned payload, transaction ID and final-beat indication
  logic [3:0] RID; // ID of the returned read beat
  logic [31:0] RDATA; // 32-bit read payload
  logic RLAST; // Final read beat of the burst
  logic RVALID; // Read payload is valid
  logic RREADY; // Master can accept the read beat

  // Modports define the direction of each signal as seen from the master and slave.
  modport master (input ACLK, ARESETn, AWREADY, WREADY, BID, BRESP, BVALID, ARREADY, RID, RDATA, RLAST, RVALID,
                  output AWID, AWADDR, AWLEN, AWBURST, AWLOCK, AWCACHE, AWPROT, AWVALID, WDATA, WSTRB, WLAST, WVALID, BREADY, ARID, ARADDR, ARLEN, ARBURST, ARLOCK, ARCACHE, ARPROT, ARVALID, RREADY);
  modport slave  (input ACLK, ARESETn, AWID, AWADDR, AWLEN, AWBURST, AWLOCK, AWCACHE, AWPROT, AWVALID, WDATA, WSTRB, WLAST, WVALID, BREADY, ARID, ARADDR, ARLEN, ARBURST, ARLOCK, ARCACHE, ARPROT, ARVALID, RREADY,
                  output AWREADY, WREADY, BID, BRESP, BVALID, ARREADY, RID, RDATA, RLAST, RVALID);

  // Protocol assertion: once stalled, VALID and payload stay stable.
  write_address_stable: assert property (@(posedge ACLK) disable iff (!ARESETn)
    AWVALID && !AWREADY |=> AWVALID && $stable({AWID, AWADDR, AWLEN, AWBURST, AWLOCK, AWCACHE, AWPROT}))
    else $fatal(1, "%m: AW payload/VALID changed during backpressure");
  write_data_stable: assert property (@(posedge ACLK) disable iff (!ARESETn)
    WVALID && !WREADY |=> WVALID && $stable({WDATA, WSTRB, WLAST}))
    else $fatal(1, "%m: W payload/VALID changed during backpressure");
  write_response_stable: assert property (@(posedge ACLK) disable iff (!ARESETn)
    BVALID && !BREADY |=> BVALID && $stable({BID, BRESP}))
    else $fatal(1, "%m: B payload/VALID changed during backpressure");
  read_address_stable: assert property (@(posedge ACLK) disable iff (!ARESETn)
    ARVALID && !ARREADY |=> ARVALID && $stable({ARID, ARADDR, ARLEN, ARBURST, ARLOCK, ARCACHE, ARPROT}))
    else $fatal(1, "%m: AR payload/VALID changed during backpressure");
  read_data_stable: assert property (@(posedge ACLK) disable iff (!ARESETn)
    RVALID && !RREADY |=> RVALID && $stable({RID, RDATA, RLAST}))
    else $fatal(1, "%m: R payload/VALID changed during backpressure");
endinterface
