// Design classes are included in dependency order so that the interconnect can instantiate its component objects.
`timescale 1ns/1ps
package axi_model_pkg;
  import axi_types_pkg::*;
  `include "address_decoder.sv"
  `include "round_robin_arbiter.sv"
  `include "id_tracker.sv"
  `include "master_buffer.sv"
  `include "slave_port_state.sv"
  `include "axi_interconnect.sv"
endpackage
