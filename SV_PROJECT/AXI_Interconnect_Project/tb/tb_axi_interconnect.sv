// The top-level testbench connects four masters and four slaves, generates clock and reset, and executes the directed tests.
`timescale 1ns/1ps
module tb_axi_interconnect;
  import axi_types_pkg::*;
  import axi_model_pkg::*;
  import axi_tb_pkg::*;
  bit ACLK=0;
  bit ARESETn=0;
  always #5 ACLK=~ACLK;
  axi_master_if master_interface[0:NUMBER_OF_PORTS-1](ACLK,ARESETn);
  axi_slave_if slave_interface[0:NUMBER_OF_PORTS-1](ACLK,ARESETn);
  axi_interconnect interconnect_model;
  axi_master_model master_models[NUMBER_OF_PORTS];
  axi_slave_model slave_models[NUMBER_OF_PORTS];
  int number_of_tests_passed=0;
  int write_address_stall_count[NUMBER_OF_PORTS], write_data_stall_count[NUMBER_OF_PORTS], read_address_stall_count[NUMBER_OF_PORTS];
  int write_response_stall_count[NUMBER_OF_PORTS], read_data_stall_count[NUMBER_OF_PORTS];
  // Count actual stalled cycles on every channel to verify that the backpressure test exercises them.
  for (genvar port_number=0; port_number<NUMBER_OF_PORTS; port_number++) begin : stall_monitor
    initial begin
      write_address_stall_count[port_number]=0;
      write_data_stall_count[port_number]=0;
      read_address_stall_count[port_number]=0;
      write_response_stall_count[port_number]=0;
      read_data_stall_count[port_number]=0;
    end
    always @(posedge ACLK) if (ARESETn) begin
      if (slave_interface[port_number].AWVALID && !slave_interface[port_number].AWREADY) write_address_stall_count[port_number]++;
      if (slave_interface[port_number].WVALID && !slave_interface[port_number].WREADY) write_data_stall_count[port_number]++;
      if (slave_interface[port_number].ARVALID && !slave_interface[port_number].ARREADY) read_address_stall_count[port_number]++;
      if (master_interface[port_number].BVALID && !master_interface[port_number].BREADY) write_response_stall_count[port_number]++;
      if (master_interface[port_number].RVALID && !master_interface[port_number].RREADY) read_data_stall_count[port_number]++;
    end
  end
  // Combine the slave region number and byte offset to form a 32-bit address.
  function automatic word_type calculate_mapped_address(int slave_number, int offset);
    return (word_type'(slave_number)<<30) | word_type'(offset);
  endfunction
  // Count a test only after all its checks have completed without a fatal error.
  task automatic record_test_pass(string test_name);
    number_of_tests_passed++;
    $display("PASS TC%02d %s",number_of_tests_passed,test_name);
  endtask
  // Assert reset away from the sampling edge and check that all outgoing VALID signals clear.
  task automatic apply_reset();
    @(negedge ACLK);
    #1;
    ARESETn=0;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) master_models[master_number].initialize_master_outputs();
    repeat (3) @(posedge ACLK);
    @(negedge ACLK);
    #1;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
      if (master_models[master_number].connected_interface.BVALID !== 0 || master_models[master_number].connected_interface.RVALID !== 0 ||
          slave_models[master_number].connected_interface.AWVALID !== 0 || slave_models[master_number].connected_interface.WVALID !== 0 || slave_models[master_number].connected_interface.ARVALID !== 0)
        $fatal(1,"Reset did not clear VALID outputs");
    end
    ARESETn=1;
    repeat (2) @(posedge ACLK);
  endtask
  initial begin
    $dumpfile("axi_interconnect.vcd");
    $dumpvars(0,tb_axi_interconnect);
  end
  initial begin
    // Watchdog prevents an unaccepted request from leaving the simulation running indefinitely.
    #1000000;
    $fatal(1,"Global timeout: missing handshake or deadlock");
  end
  // Construct and connect the model objects before starting the clocked loops and directed tests.
  initial begin : test_sequence
    interconnect_model=new();
    // Interface instance arrays use constant indices when creating virtual handles.
    interconnect_model.connect_interfaces(0,master_interface[0],slave_interface[0]);
    interconnect_model.connect_interfaces(1,master_interface[1],slave_interface[1]);
    interconnect_model.connect_interfaces(2,master_interface[2],slave_interface[2]);
    interconnect_model.connect_interfaces(3,master_interface[3],slave_interface[3]);
    master_models[0]=new(master_interface[0],0);
    master_models[1]=new(master_interface[1],1);
    master_models[2]=new(master_interface[2],2);
    master_models[3]=new(master_interface[3],3);
    slave_models[0]=new(slave_interface[0]);
    slave_models[1]=new(slave_interface[1]);
    slave_models[2]=new(slave_interface[2]);
    slave_models[3]=new(slave_interface[3]);
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) master_models[master_number].initialize_master_outputs();
    fork
      interconnect_model.run_clocked_model();
      slave_models[0].run_clocked_model();
      slave_models[1].run_clocked_model();
      slave_models[2].run_clocked_model();
      slave_models[3].run_clocked_model();
    join_none
    apply_reset();
    record_test_pass("Reset clears VALID outputs");

    // TC02: Exercise all sixteen routes with real memory readback.
    for (int master_number=0; master_number<4; master_number++) begin
      for (int slave_number=0; slave_number<4; slave_number++) begin
        master_models[master_number].write_burst(calculate_mapped_address(slave_number,4*master_number),transaction_id_type'(master_number),32'h1000+master_number*16+slave_number);
        master_models[master_number].read_burst(calculate_mapped_address(slave_number,4*master_number),transaction_id_type'(slave_number),32'h1000+master_number*16+slave_number);
      end
    end
    record_test_pass("All 16 master/slave routes");

    // TC03: Four independent slave ports accept requests concurrently.
    fork
      master_models[0].write_burst(32'h00000100,0,32'h1111);
      master_models[1].write_burst(32'h40000100,0,32'h2222);
      master_models[2].write_burst(32'h80000100,0,32'h3333);
      master_models[3].write_burst(32'hc0000100,0,32'h4444);
    join
    for (int slave_number=1; slave_number<4; slave_number++)
      if (slave_models[slave_number].last_write_address_accept_time != slave_models[0].last_write_address_accept_time) $fatal(1,"Writes not parallel");
    fork
      master_models[0].read_burst(32'h00000100,0,32'h1111);
      master_models[1].read_burst(32'h40000100,0,32'h2222);
      master_models[2].read_burst(32'h80000100,0,32'h3333);
      master_models[3].read_burst(32'hc0000100,0,32'h4444);
    join
    for (int slave_number=1; slave_number<4; slave_number++)
      if (slave_models[slave_number].last_read_address_accept_time != slave_models[0].last_read_address_accept_time) $fatal(1,"Reads not parallel");
    record_test_pass("Four concurrent independent slave routes");

    // TC04/05: Reset gives round-robin starting priority to master 0.
    apply_reset();
    fork
      master_models[0].write_burst(32'h00000100,0,32'h10);
      master_models[1].write_burst(32'h00000104,1,32'h11);
      master_models[2].write_burst(32'h00000108,2,32'h12);
      master_models[3].write_burst(32'h0000010c,3,32'h13);
    join
    if (slave_models[0].accepted_write_ids.size()!=4) $fatal(1,"Missing write grants");
    for (int master_number=0; master_number<4; master_number++)
      if (slave_models[0].accepted_write_ids[master_number]!==transaction_id_type'(master_number)) $fatal(1,"Write round-robin order");
    record_test_pass("Write round-robin contention");
    fork
      master_models[0].read_burst(32'h00000100,0,32'h10);
      master_models[1].read_burst(32'h00000104,1,32'h11);
      master_models[2].read_burst(32'h00000108,2,32'h12);
      master_models[3].read_burst(32'h0000010c,3,32'h13);
    join
    if (slave_models[0].accepted_read_ids.size()!=4) $fatal(1,"Missing read grants");
    for (int master_number=0; master_number<4; master_number++)
      if (slave_models[0].accepted_read_ids[master_number]!==transaction_id_type'(master_number)) $fatal(1,"Read round-robin order");
    record_test_pass("Read round-robin contention");

    // TC06: INCR and maximum length encoded by four-bit AxLEN.
    master_models[0].write_burst(32'h40000200,5,32'h100,16,INCR);
    master_models[0].read_burst(32'h40000200,5,32'h100,16,INCR);
    for (int beat_number=0; beat_number<16; beat_number++)
      master_models[1].read_burst(32'h40000200+word_type'(4*beat_number),6,32'h100+word_type'(beat_number));
    record_test_pass("16-beat INCR burst and individual address checks");

    // TC07: FIXED writes overwrite the same address, final data is 0x203.
    master_models[0].write_burst(32'h80000200,7,32'h200,4,FIXED);
    master_models[1].read_burst(32'h80000200,7,32'h203,4,FIXED);
    master_models[1].read_burst(32'h80000204,8,0);
    record_test_pass("FIXED burst address stays constant");

    // TC08: WRAP starts at 0x32c then 0x320, 0x324, 0x328.
    master_models[2].write_burst(32'hc000032c,9,32'h300,4,WRAP);
    master_models[2].read_burst(32'hc000032c,9,32'h300,4,WRAP);
    master_models[3].read_burst(32'hc0000320,9,32'h301);
    master_models[3].read_burst(32'hc0000324,9,32'h302);
    master_models[3].read_burst(32'hc0000328,9,32'h303);
    master_models[3].read_burst(32'hc000032c,9,32'h300);
    record_test_pass("WRAP burst address boundary");

    // TC09: WSTRB=0101 changes only bytes 0 and 2.
    master_models[0].write_burst(32'h00000400,2,32'h11223344);
    master_models[0].write_burst(32'h00000400,2,32'haabbccdd,1,INCR,4'b0101);
    master_models[0].read_burst(32'h00000400,2,32'h11bb33dd);
    record_test_pass("WSTRB byte enables");

    // TC10: W can precede AW, and AW can precede W by several clocks.
    master_models[0].send_write_data(32'h12345678);
    repeat (5) @(posedge ACLK);
    master_models[0].send_write_address(32'h40000404,3);
    master_models[0].receive_and_check_write_response(3);
    master_models[0].read_burst(32'h40000404,3,32'h12345678);
    master_models[0].send_write_address(32'h40000408,4);
    repeat (5) @(posedge ACLK);
    master_models[0].send_write_data(32'h87654321);
    master_models[0].receive_and_check_write_response(4);
    master_models[0].read_burst(32'h40000408,4,32'h87654321);
    record_test_pass("Independent AW/W timing");

    // TC11: All defined address sideband bits travel unchanged.
    master_models[1].send_write_address(32'h80000400,8,1,INCR,2'b10,4'ha,3'b101);
    master_models[1].send_write_data(32'hface1234);
    master_models[1].receive_and_check_write_response(8);
    if (slave_models[2].write_command.lock_attribute!==2'b10 || slave_models[2].write_command.cache_attribute!==4'ha ||
        slave_models[2].write_command.protection_attribute!==3'b101) $fatal(1,"AW sideband mismatch");
    master_models[1].send_read_address(32'h80000400,7,1,INCR,2'b01,4'h5,3'b011);
    master_models[1].receive_and_check_read_data(7,32'hface1234,1);
    if (slave_models[2].read_command.lock_attribute!==2'b01 || slave_models[2].read_command.cache_attribute!==4'h5 ||
        slave_models[2].read_command.protection_attribute!==3'b011) $fatal(1,"AR sideband mismatch");
    record_test_pass("LOCK/CACHE/PROT routing");

    // TC12: Observe AW/W/AR stalls and hold BREADY/RREADY low.
    begin : backpressure_test
      int previous_write_address_stalls,previous_write_data_stalls,previous_read_address_stalls,previous_write_response_stalls,previous_read_data_stalls;
      previous_write_address_stalls=write_address_stall_count[1];
      previous_write_data_stalls=write_data_stall_count[1];
      previous_read_address_stalls=read_address_stall_count[1];
      previous_write_response_stalls=write_response_stall_count[0];
      previous_read_data_stalls=read_data_stall_count[0];
      slave_models[1].block_write_address=1;
      slave_models[1].block_write_data=1;
      master_models[0].send_write_address(32'h40000500,1);
      master_models[0].send_write_data(32'hdeadbeef);
      repeat (6) @(posedge ACLK);
      #1;
      slave_models[1].block_write_address=0;
      repeat (6) @(posedge ACLK);
      #1;
      slave_models[1].block_write_data=0;
      repeat (10) @(posedge ACLK);
      master_models[0].receive_and_check_write_response(1);
      slave_models[1].block_read_address=1;
      master_models[0].send_read_address(32'h40000500,1);
      repeat (6) @(posedge ACLK);
      #1;
      slave_models[1].block_read_address=0;
      repeat (10) @(posedge ACLK);
      master_models[0].receive_and_check_read_data(1,32'hdeadbeef,1);
      if (write_address_stall_count[1]<=previous_write_address_stalls || write_data_stall_count[1]<=previous_write_data_stalls || read_address_stall_count[1]<=previous_read_address_stalls ||
          write_response_stall_count[0]<=previous_write_response_stalls || read_data_stall_count[0]<=previous_read_data_stalls) $fatal(1,"Missing intended stall");
    end
    record_test_pass("Five-channel backpressure and stability assertions");

    // TC13: Independent read and write paths, same slave, different addresses.
    master_models[1].write_burst(32'h00000500,4,32'habcdef01);
    fork
      master_models[1].write_burst(32'h00000504,4,32'habcdef02);
      master_models[1].read_burst(32'h00000500,4,32'habcdef01);
    join
    master_models[1].read_burst(32'h00000504,4,32'habcdef02);
    record_test_pass("Simultaneous read/write with same numeric ID");

    // TC14: Slow S0, fast S1; different IDs may return out of order.
    slave_models[0].write_response_delay=45;
    master_models[0].send_write_address(32'h00000600,1);
    master_models[0].send_write_data(32'h11110000);
    master_models[0].send_write_address(32'h40000600,2);
    master_models[0].send_write_data(32'h22220000);
    master_models[0].receive_and_check_write_response(2);
    master_models[0].receive_and_check_write_response(1);
    slave_models[0].write_response_delay=0;
    record_test_pass("Outstanding writes and out-of-order B responses");

    // TC15: Different-ID read completion order can differ from issue order.
    slave_models[0].read_response_delay=45;
    master_models[0].send_read_address(32'h00000600,1);
    master_models[0].send_read_address(32'h40000600,2);
    master_models[0].receive_and_check_read_data(2,32'h22220000,1);
    master_models[0].receive_and_check_read_data(1,32'h11110000,1);
    slave_models[0].read_response_delay=0;
    record_test_pass("Outstanding reads and out-of-order R responses");

    // TC16: Same ID from one master is serialized; same ID on different masters is legal.
    slave_models[0].write_response_delay=25;
    begin : same_id_write_order
      int previous_slave1_writes;
      previous_slave1_writes=slave_models[1].accepted_write_ids.size();
      master_models[0].send_write_address(32'h00000604,6);
      master_models[0].send_write_data(32'h33330000);
      master_models[0].send_write_address(32'h40000604,6);
      master_models[0].send_write_data(32'h44440000);
      master_models[0].receive_and_check_write_response(6);
      if (slave_models[1].accepted_write_ids.size() != previous_slave1_writes)
        $fatal(1,"Second same-ID write issued before first response was retired");
      master_models[0].receive_and_check_write_response(6);
    end
    slave_models[0].write_response_delay=0;
    slave_models[0].read_response_delay=25;
    master_models[0].send_read_address(32'h00000604,6);
    master_models[0].send_read_address(32'h40000604,6);
    master_models[0].receive_and_check_read_data(6,32'h33330000,1);
    master_models[0].receive_and_check_read_data(6,32'h44440000,1);
    slave_models[0].read_response_delay=0;
    fork
      master_models[1].read_burst(32'h00000604,6,32'h33330000);
      master_models[2].read_burst(32'h00000600,6,32'h11110000);
    join
    record_test_pass("Same-ID ordering and per-master ID ownership");

    // TC17: Error response from the slave, beyond the implemented memory.
    master_models[0].send_write_address(32'h00001000,3);
    master_models[0].send_write_data(32'h0);
    master_models[0].receive_and_check_write_response(3,SLVERR);
    record_test_pass("BRESP error propagation");

    // TC18: Reset discards outstanding transactions and clears slave memory.
    slave_models[0].read_response_delay=100;
    master_models[0].send_read_address(32'h00000604,6);
    repeat (5) @(posedge ACLK);
    apply_reset();
    slave_models[0].read_response_delay=0;
    master_models[0].write_burst(32'h00000604,6,32'h77778888);
    master_models[0].read_burst(32'h00000604,6,32'h77778888);
    record_test_pass("Reset during pending transaction and recovery");
    repeat (2) @(posedge ACLK);
    for (int master_number=0; master_number<4; master_number++) begin
      if (interconnect_model.master_buffers[master_number].write_addresses.size()!=0 ||
          interconnect_model.master_buffers[master_number].write_data.size()!=0 ||
          interconnect_model.master_buffers[master_number].read_addresses.size()!=0 ||
          interconnect_model.master_buffers[master_number].write_responses.size()!=0 ||
          interconnect_model.master_buffers[master_number].read_responses.size()!=0 ||
          interconnect_model.slave_ports[master_number].write_state!=WRITE_IDLE ||
          interconnect_model.slave_ports[master_number].read_state!=READ_IDLE)
        $fatal(1,"Outstanding traffic remains at end of test");
    end
    // A successful regression requires all eighteen directed tests to finish.
    if (number_of_tests_passed != 18) $fatal(1,"Incomplete regression");
    $display("TEST_RESULT=PASS SV_TESTS=%0d/18",number_of_tests_passed);
    $finish;
  end
endmodule
