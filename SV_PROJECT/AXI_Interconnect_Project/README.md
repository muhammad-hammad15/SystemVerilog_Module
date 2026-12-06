# 4 x 4 AXI Interconnect — SystemVerilog Project

## Objective

The objective of this project is to model a 4 x 4 AXI interconnect in SystemVerilog using object-oriented programming. The interconnect connects four masters to four slaves and handles address decoding, round-robin arbitration, data routing, response routing, transaction IDs, burst transfers and backpressure. The interface names and widths follow the signal table in `Interconnect_Model.docx`.

## Project structure

| File / folder | Description |
|---|---|
| `interfaces/axi_master_if.sv` | Master-side AXI interface, modports and protocol assertions |
| `interfaces/axi_slave_if.sv` | Slave-side AXI interface, modports and protocol assertions |
| `classes/axi_types_pkg.sv` | Constants, transaction structures and burst address function |
| `classes/address_decoder.sv` | Selects a slave using address bits [31:30] |
| `classes/round_robin_arbiter.sv` | Selects a requesting master and rotates priority |
| `classes/id_tracker.sv` | Tracks active read and write IDs for each master |
| `classes/master_buffer.sv` | Stores the five channel queues for each master |
| `classes/slave_port_state.sv` | Stores active commands, owners, beat counts and arbitration objects |
| `classes/axi_interconnect.sv` | Main interconnect class and routing functions |
| `classes/axi_model_pkg.sv` | Design class package |
| `tb/axi_master_model.sv` | Request generation and response checking tasks |
| `tb/axi_slave_model.sv` | Slave memory and burst response model |
| `tb/axi_tb_pkg.sv` | Testbench class package |
| `tb/tb_axi_interconnect.sv` | Top module and 18 directed test cases |
| `sim/files.f`, `sim/Makefile`, `run_sim.sh` | Compilation and simulation setup |
| `docs/` | Project report, interface mapping, test plan and source walkthrough |
| `results/` | Source audit and simulation status |

## Architecture and operation

The top-level testbench creates four master objects, four slave memory objects and one interconnect object. The classes communicate through virtual interface handles. Each slave port has an independent read and write arbiter. The interconnect captures incoming AW, W and AR transfers in queues, selects the target slave and retains the originating master number until the response is routed back. The same transaction ID can be used by different masters. Repeated IDs from one master are serialized in the same direction.

![Overall project architecture](docs/Overall_Architecture.png)

### Address map

| Slave | Address region | Implemented memory |
|---|---|---|
| 0 | 0x00000000–0x3FFFFFFF | 0x00000000–0x00000FFF |
| 1 | 0x40000000–0x7FFFFFFF | 0x40000000–0x40000FFF |
| 2 | 0x80000000–0xBFFFFFFF | 0x80000000–0x80000FFF |
| 3 | 0xC0000000–0xFFFFFFFF | 0xC0000000–0xC0000FFF |

### Main features

- Five independent AXI channels with VALID/READY handshakes.
- 32-bit addresses and data, 4-bit transaction IDs and 4-bit burst lengths.
- FIXED, INCR and WRAP bursts with 1–16 beats (WRAP: 2, 4, 8 or 16).
- WSTRB byte enables, WLAST/RLAST checking and BRESP forwarding.
- Per-master queues, round-robin contention handling and parallel transactions.
- Self-checking directed tests and protocol stability assertions.

## Running the simulation

From the project directory, execute:

```bash
bash run_sim.sh xrun
```

The direct Xcelium command is:

```bash
cd sim
xrun -64bit -sv -f files.f -top tb_axi_interconnect -access +rwc -licqueue -l ../results/simulation.log
```

The run script also supports VCS (`bash run_sim.sh vcs`) and Questa (`bash run_sim.sh questa`). A simulator with SystemVerilog class, queue, virtual interface and assertion support is required.

From the project directory, inspect the output and waveform:

```bash
cat results/simulation.log
gtkwave sim/axi_interconnect.vcd
```

The testbench prints the following summary if all tests complete successfully:

```text
TEST_RESULT=PASS SV_TESTS=18/18
```

## Verification

The directed test plan checks all sixteen master/slave routes, parallel access, arbitration, burst types, byte strobes, independent AW/W timing, attribute forwarding, backpressure, simultaneous read/write, outstanding transactions, ID ordering, error response and reset recovery. Each interface has five stability assertions. A simulation timeout detects incomplete transfers.

The source audit can be run using `python3 docs/check_interfaces.py`. It checks the 34 interface signals and widths on each interface, modport directions, assertion count, file paths and test completion calls. The audit is not a simulator regression. The actual SystemVerilog simulation result is pending.

## Model assumptions

This is a behavioral SystemVerilog model rather than synthesizable RTL. The assignment interface does not include transfer size or read response status, so transfers are aligned four-byte beats and invalid memory reads return zero. Writes outside the implemented memory return SLVERR. LOCK, CACHE and PROT are forwarded without implementing lock, cache or permission policies. Each slave has 4 KiB of memory and supports one active read and one active write. Each master has address queues of depth four, a write-data queue of depth sixteen, and response queues of depth sixteen. Different-ID transactions may complete out of order across slaves. Reset is active low and sampled on the rising edge of ACLK; model outputs change on the falling edge. No additional interface signals are used.
