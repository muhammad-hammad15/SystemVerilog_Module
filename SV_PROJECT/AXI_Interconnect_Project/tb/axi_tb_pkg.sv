// The master and slave model classes are grouped in a package for use by the testbench.
`timescale 1ns/1ps
package axi_tb_pkg;
  import axi_types_pkg::*;
  `include "axi_master_model.sv"
  `include "axi_slave_model.sv"
endpackage
