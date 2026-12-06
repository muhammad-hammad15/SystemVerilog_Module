# Interface mapping — Interconnect_Model.docx, page 2

Both `axi_master_if.sv` and `axi_slave_if.sv` declare the following exact set. Direction is from the perspective of an AXI master; the slave modport reverses the data/control directions. Clock and reset are inputs to both roles.

| Channel | Signal | Width | Direction from master |
|---|---|---|---|
| Global | ACLK | 1 | Input |
| Global | ARESETn | 1 | Input |
| AW | AWID | [3:0] | Output |
| AW | AWADDR | [31:0] | Output |
| AW | AWLEN | [3:0] | Output |
| AW | AWBURST | [1:0] | Output |
| AW | AWLOCK | [1:0] | Output |
| AW | AWCACHE | [3:0] | Output |
| AW | AWPROT | [2:0] | Output |
| AW | AWVALID | 1 | Output |
| AW | AWREADY | 1 | Input |
| W | WDATA | [31:0] | Output |
| W | WSTRB | [3:0] | Output |
| W | WLAST | 1 | Output |
| W | WVALID | 1 | Output |
| W | WREADY | 1 | Input |
| B | BID | [3:0] | Input |
| B | BRESP | [1:0] | Input |
| B | BVALID | 1 | Input |
| B | BREADY | 1 | Output |
| AR | ARID | [3:0] | Output |
| AR | ARADDR | [31:0] | Output |
| AR | ARLEN | [3:0] | Output |
| AR | ARBURST | [1:0] | Output |
| AR | ARLOCK | [1:0] | Output |
| AR | ARCACHE | [3:0] | Output |
| AR | ARPROT | [2:0] | Output |
| AR | ARVALID | 1 | Output |
| AR | ARREADY | 1 | Input |
| R | RID | [3:0] | Input |
| R | RDATA | [31:0] | Input |
| R | RLAST | 1 | Input |
| R | RVALID | 1 | Input |
| R | RREADY | 1 | Output |

34/34 per interface. No additional AXI signals are declared. Internal class state and testbench controls are not interface signals. The assignment's table is treated as the contract rather than silently substituting full AXI4. See README for the limitations imposed by this choice.
