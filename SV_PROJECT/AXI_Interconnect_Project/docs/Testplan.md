# Directed verification plan

All cases below have executable self-checks in `tb/tb_axi_interconnect.sv`. Their status is **coded, simulation pending**. No PASS verdict is inferred from the static source audit.

| TC | Functionality | Stimulus | Response check |
|---|---|---|---|
| 01 | Reset | Hold ARESETn low for three rising edges | Master B/R and slave AW/W/AR VALID cleared |
| 02 | Address routing | Each master writes then reads each of 4 slaves | All 16 address/ID/data combinations |
| 03 | Parallel routes | Four simultaneous writes and reads to distinct slaves | Matching data, IDs and equal slave AW/AR acceptance times |
| 04 | Write arbitration | Four masters request S0 after reset | Accepted AW IDs in order 0,1,2,3; all B responses |
| 05 | Read arbitration | Four simultaneous S0 reads | AR IDs 0,1,2,3 and correct read data |
| 06 | INCR | 16 beats at 0x40000200 with data 0x100..0x10F | Burst readback, 16 individual word reads, last beat |
| 07 | FIXED | Four writes at 0x80000200, data 0x200..0x203 | Four reads equal 0x203; adjacent address stays zero |
| 08 | WRAP | Four beats at 0xC000032C, data 0x300..0x303 | Address order 32C,320,324,328; independent single reads |
| 09 | WSTRB | 0x11223344 then 0xAABBCCDD with mask 0101 | Readback 0x11BB33DD |
| 10 | AW/W independence | W five clocks before AW, then AW before W | Correct B ID and memory readback for each |
| 11 | Sidebands | Nonzero AW/AR LOCK, CACHE, PROT | Compare captured slave address attributes bit-for-bit |
| 12 | Backpressure | Stall AW/W/AR at slave; hold BREADY/RREADY low at master | All five stall counters increase; stable payload assertions; correct readback |
| 13 | Concurrent read/write | Read and write same slave, same numeric ID, different addresses | Both operations complete correctly; write readback |
| 14 | Outstanding writes | Slow S0 ID1, fast S1 ID2 | B ID2 before B ID1 |
| 15 | Outstanding reads | Slow S0 ID1, fast S1 ID2 | R ID2 before R ID1, correct data |
| 16 | Same-ID ordering | Two writes and reads from M0 with ID6; two other masters reuse ID6 | Second AW not accepted before first B retired; same-ID R data order; per-master routing |
| 17 | BRESP propagation | Write outside 4 KiB memory at 0x00001000 | BID3 and BRESP=SLVERR |
| 18 | Reset recovery | Reset during delayed read, reuse its ID after reset | Successful new write/read and empty queues at end |

All eight interfaces have five SVA properties checking VALID and payload stability under stalls. The interconnect and memory check beat counts, WLAST/RLAST and returned IDs. The top checks all queues and slave states at the end, and has a 1 ms simulation-time watchdog.
