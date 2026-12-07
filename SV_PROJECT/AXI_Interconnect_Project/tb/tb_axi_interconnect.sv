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
  // Zero selects the complete regression; 1 through 18 select an individual test.
  int selected_test_number=0;
  int current_test_number=0;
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
  // Passive logging counters: AW, W, B, AR, R, in that order.
  bit [31:0] master_transfers[NUMBER_OF_PORTS][5], slave_transfers[NUMBER_OF_PORTS][5];
  bit [31:0] master_stalls[NUMBER_OF_PORTS][5], slave_stalls[NUMBER_OF_PORTS][5];
  int unsigned initial_b_checks, initial_r_checks;
  // Observe both sides without changing any interface outputs.
  for (genvar log_port=0; log_port<NUMBER_OF_PORTS; log_port++) begin : transaction_log
    always @(posedge ACLK) if (ARESETn) begin
      if (master_interface[log_port].AWVALID && master_interface[log_port].AWREADY) begin
        master_transfers[log_port][0]++;
        $display("AXI_INFO [%0.3f ns] TC%02d M%0d AW VALID=1 READY=1 AWADDR=%08h AWID=%h AWLEN=%0d BEATS=%0d AWBURST=%02b AWLOCK=%02b AWCACHE=%h AWPROT=%03b",
                 $realtime,current_test_number,log_port,master_interface[log_port].AWADDR, master_interface[log_port].AWID, master_interface[log_port].AWLEN, int'(master_interface[log_port].AWLEN)+1, master_interface[log_port].AWBURST, master_interface[log_port].AWLOCK, master_interface[log_port].AWCACHE, master_interface[log_port].AWPROT);
      end else if (master_interface[log_port].AWVALID && !master_interface[log_port].AWREADY) begin
        master_stalls[log_port][0]++;
        $display("STALL_INFO [%0.3f ns] TC%02d M%0d AW VALID=1 READY=0 AWADDR=%08h AWID=%h AWLEN=%0d BEATS=%0d AWBURST=%02b AWLOCK=%02b AWCACHE=%h AWPROT=%03b",
                 $realtime,current_test_number,log_port,master_interface[log_port].AWADDR, master_interface[log_port].AWID, master_interface[log_port].AWLEN, int'(master_interface[log_port].AWLEN)+1, master_interface[log_port].AWBURST, master_interface[log_port].AWLOCK, master_interface[log_port].AWCACHE, master_interface[log_port].AWPROT);
      end
      if (master_interface[log_port].WVALID && master_interface[log_port].WREADY) begin
        master_transfers[log_port][1]++;
        $display("AXI_INFO [%0.3f ns] TC%02d M%0d W VALID=1 READY=1 WDATA=%08h WSTRB=%04b WLAST=%b",
                 $realtime,current_test_number,log_port,master_interface[log_port].WDATA, master_interface[log_port].WSTRB, master_interface[log_port].WLAST);
      end else if (master_interface[log_port].WVALID && !master_interface[log_port].WREADY) begin
        master_stalls[log_port][1]++;
        $display("STALL_INFO [%0.3f ns] TC%02d M%0d W VALID=1 READY=0 WDATA=%08h WSTRB=%04b WLAST=%b",
                 $realtime,current_test_number,log_port,master_interface[log_port].WDATA, master_interface[log_port].WSTRB, master_interface[log_port].WLAST);
      end
      if (master_interface[log_port].BVALID && master_interface[log_port].BREADY) begin
        master_transfers[log_port][2]++;
        $display("AXI_INFO [%0.3f ns] TC%02d M%0d B VALID=1 READY=1 BID=%h BRESP=%02b",
                 $realtime,current_test_number,log_port,master_interface[log_port].BID, master_interface[log_port].BRESP);
      end else if (master_interface[log_port].BVALID && !master_interface[log_port].BREADY) begin
        master_stalls[log_port][2]++;
        $display("STALL_INFO [%0.3f ns] TC%02d M%0d B VALID=1 READY=0 BID=%h BRESP=%02b",
                 $realtime,current_test_number,log_port,master_interface[log_port].BID, master_interface[log_port].BRESP);
      end
      if (master_interface[log_port].ARVALID && master_interface[log_port].ARREADY) begin
        master_transfers[log_port][3]++;
        $display("AXI_INFO [%0.3f ns] TC%02d M%0d AR VALID=1 READY=1 ARADDR=%08h ARID=%h ARLEN=%0d BEATS=%0d ARBURST=%02b ARLOCK=%02b ARCACHE=%h ARPROT=%03b",
                 $realtime,current_test_number,log_port,master_interface[log_port].ARADDR, master_interface[log_port].ARID, master_interface[log_port].ARLEN, int'(master_interface[log_port].ARLEN)+1, master_interface[log_port].ARBURST, master_interface[log_port].ARLOCK, master_interface[log_port].ARCACHE, master_interface[log_port].ARPROT);
      end else if (master_interface[log_port].ARVALID && !master_interface[log_port].ARREADY) begin
        master_stalls[log_port][3]++;
        $display("STALL_INFO [%0.3f ns] TC%02d M%0d AR VALID=1 READY=0 ARADDR=%08h ARID=%h ARLEN=%0d BEATS=%0d ARBURST=%02b ARLOCK=%02b ARCACHE=%h ARPROT=%03b",
                 $realtime,current_test_number,log_port,master_interface[log_port].ARADDR, master_interface[log_port].ARID, master_interface[log_port].ARLEN, int'(master_interface[log_port].ARLEN)+1, master_interface[log_port].ARBURST, master_interface[log_port].ARLOCK, master_interface[log_port].ARCACHE, master_interface[log_port].ARPROT);
      end
      if (master_interface[log_port].RVALID && master_interface[log_port].RREADY) begin
        master_transfers[log_port][4]++;
        $display("AXI_INFO [%0.3f ns] TC%02d M%0d R VALID=1 READY=1 RID=%h RDATA=%08h RLAST=%b",
                 $realtime,current_test_number,log_port,master_interface[log_port].RID, master_interface[log_port].RDATA, master_interface[log_port].RLAST);
      end else if (master_interface[log_port].RVALID && !master_interface[log_port].RREADY) begin
        master_stalls[log_port][4]++;
        $display("STALL_INFO [%0.3f ns] TC%02d M%0d R VALID=1 READY=0 RID=%h RDATA=%08h RLAST=%b",
                 $realtime,current_test_number,log_port,master_interface[log_port].RID, master_interface[log_port].RDATA, master_interface[log_port].RLAST);
      end
      if (slave_interface[log_port].AWVALID && slave_interface[log_port].AWREADY) begin
        slave_transfers[log_port][0]++;
        $display("AXI_INFO [%0.3f ns] TC%02d S%0d AW VALID=1 READY=1 AWADDR=%08h AWID=%h AWLEN=%0d BEATS=%0d AWBURST=%02b AWLOCK=%02b AWCACHE=%h AWPROT=%03b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].AWADDR, slave_interface[log_port].AWID, slave_interface[log_port].AWLEN, int'(slave_interface[log_port].AWLEN)+1, slave_interface[log_port].AWBURST, slave_interface[log_port].AWLOCK, slave_interface[log_port].AWCACHE, slave_interface[log_port].AWPROT);
      end else if (slave_interface[log_port].AWVALID && !slave_interface[log_port].AWREADY) begin
        slave_stalls[log_port][0]++;
        $display("STALL_INFO [%0.3f ns] TC%02d S%0d AW VALID=1 READY=0 AWADDR=%08h AWID=%h AWLEN=%0d BEATS=%0d AWBURST=%02b AWLOCK=%02b AWCACHE=%h AWPROT=%03b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].AWADDR, slave_interface[log_port].AWID, slave_interface[log_port].AWLEN, int'(slave_interface[log_port].AWLEN)+1, slave_interface[log_port].AWBURST, slave_interface[log_port].AWLOCK, slave_interface[log_port].AWCACHE, slave_interface[log_port].AWPROT);
      end
      if (slave_interface[log_port].WVALID && slave_interface[log_port].WREADY) begin
        slave_transfers[log_port][1]++;
        $display("AXI_INFO [%0.3f ns] TC%02d S%0d W VALID=1 READY=1 WDATA=%08h WSTRB=%04b WLAST=%b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].WDATA, slave_interface[log_port].WSTRB, slave_interface[log_port].WLAST);
      end else if (slave_interface[log_port].WVALID && !slave_interface[log_port].WREADY) begin
        slave_stalls[log_port][1]++;
        $display("STALL_INFO [%0.3f ns] TC%02d S%0d W VALID=1 READY=0 WDATA=%08h WSTRB=%04b WLAST=%b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].WDATA, slave_interface[log_port].WSTRB, slave_interface[log_port].WLAST);
      end
      if (slave_interface[log_port].BVALID && slave_interface[log_port].BREADY) begin
        slave_transfers[log_port][2]++;
        $display("AXI_INFO [%0.3f ns] TC%02d S%0d B VALID=1 READY=1 BID=%h BRESP=%02b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].BID, slave_interface[log_port].BRESP);
      end else if (slave_interface[log_port].BVALID && !slave_interface[log_port].BREADY) begin
        slave_stalls[log_port][2]++;
        $display("STALL_INFO [%0.3f ns] TC%02d S%0d B VALID=1 READY=0 BID=%h BRESP=%02b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].BID, slave_interface[log_port].BRESP);
      end
      if (slave_interface[log_port].ARVALID && slave_interface[log_port].ARREADY) begin
        slave_transfers[log_port][3]++;
        $display("AXI_INFO [%0.3f ns] TC%02d S%0d AR VALID=1 READY=1 ARADDR=%08h ARID=%h ARLEN=%0d BEATS=%0d ARBURST=%02b ARLOCK=%02b ARCACHE=%h ARPROT=%03b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].ARADDR, slave_interface[log_port].ARID, slave_interface[log_port].ARLEN, int'(slave_interface[log_port].ARLEN)+1, slave_interface[log_port].ARBURST, slave_interface[log_port].ARLOCK, slave_interface[log_port].ARCACHE, slave_interface[log_port].ARPROT);
      end else if (slave_interface[log_port].ARVALID && !slave_interface[log_port].ARREADY) begin
        slave_stalls[log_port][3]++;
        $display("STALL_INFO [%0.3f ns] TC%02d S%0d AR VALID=1 READY=0 ARADDR=%08h ARID=%h ARLEN=%0d BEATS=%0d ARBURST=%02b ARLOCK=%02b ARCACHE=%h ARPROT=%03b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].ARADDR, slave_interface[log_port].ARID, slave_interface[log_port].ARLEN, int'(slave_interface[log_port].ARLEN)+1, slave_interface[log_port].ARBURST, slave_interface[log_port].ARLOCK, slave_interface[log_port].ARCACHE, slave_interface[log_port].ARPROT);
      end
      if (slave_interface[log_port].RVALID && slave_interface[log_port].RREADY) begin
        slave_transfers[log_port][4]++;
        $display("AXI_INFO [%0.3f ns] TC%02d S%0d R VALID=1 READY=1 RID=%h RDATA=%08h RLAST=%b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].RID, slave_interface[log_port].RDATA, slave_interface[log_port].RLAST);
      end else if (slave_interface[log_port].RVALID && !slave_interface[log_port].RREADY) begin
        slave_stalls[log_port][4]++;
        $display("STALL_INFO [%0.3f ns] TC%02d S%0d R VALID=1 READY=0 RID=%h RDATA=%08h RLAST=%b",
                 $realtime,current_test_number,log_port,slave_interface[log_port].RID, slave_interface[log_port].RDATA, slave_interface[log_port].RLAST);
      end
    end
  end
  // Combine the slave region number and byte offset to form a 32-bit address.
  function automatic word_type calculate_mapped_address(int slave_number, int offset);
    return (word_type'(slave_number)<<30) | word_type'(offset);
  endfunction
  // Mark the actual test number in the log and in the waveform.
  task automatic start_test(int test_number);
    current_test_number=test_number;
    initial_b_checks=0;
    initial_r_checks=0;
    for (int port_number=0; port_number<NUMBER_OF_PORTS; port_number++) begin
      initial_b_checks+=master_models[port_number].write_response_checks;
      initial_r_checks+=master_models[port_number].read_data_checks;
      for (int channel_number=0; channel_number<5; channel_number++) begin
        master_transfers[port_number][channel_number]=0;
        slave_transfers[port_number][channel_number]=0;
        master_stalls[port_number][channel_number]=0;
        slave_stalls[port_number][channel_number]=0;
      end
    end
    $display("START TC%02d [%0.3f ns]",current_test_number,$realtime);
    case (test_number)
      1: $display("TEST_INFO TC01: Reset clears VALID outputs");
      2: $display("TEST_INFO TC02: All 16 master/slave routes");
      3: $display("TEST_INFO TC03: Four concurrent independent slave routes");
      4: $display("TEST_INFO TC04: Write round-robin contention");
      5: $display("TEST_INFO TC05: Read round-robin contention");
      6: $display("TEST_INFO TC06: 16-beat INCR burst and individual address checks");
      7: $display("TEST_INFO TC07: FIXED burst address stays constant");
      8: $display("TEST_INFO TC08: WRAP burst address boundary");
      9: $display("TEST_INFO TC09: WSTRB byte enables");
      10: $display("TEST_INFO TC10: Independent AW/W timing");
      11: $display("TEST_INFO TC11: LOCK/CACHE/PROT routing");
      12: $display("TEST_INFO TC12: Five-channel backpressure and stability assertions");
      13: $display("TEST_INFO TC13: Simultaneous read/write with same numeric ID");
      14: $display("TEST_INFO TC14: Outstanding writes and out-of-order B responses");
      15: $display("TEST_INFO TC15: Outstanding reads and out-of-order R responses");
      16: $display("TEST_INFO TC16: Same-ID ordering and per-master ID ownership");
      17: $display("TEST_INFO TC17: BRESP error propagation");
      18: $display("TEST_INFO TC18: Reset during pending transaction and recovery");
      default: ;
    endcase
  endtask
  // Count a test only after all its checks have completed without a fatal error.
  task automatic record_test_pass(string test_name);
    int unsigned b_checks, r_checks;
    b_checks=0; r_checks=0;
    for (int port_number=0; port_number<NUMBER_OF_PORTS; port_number++) begin
      b_checks+=master_models[port_number].write_response_checks;
      r_checks+=master_models[port_number].read_data_checks;
      $display("TEST_COUNT TC%02d M%0d accepted: AW=%0d W=%0d B=%0d AR=%0d R=%0d",
               current_test_number,port_number, master_transfers[port_number][0], master_transfers[port_number][1], master_transfers[port_number][2], master_transfers[port_number][3], master_transfers[port_number][4]);
      $display("TEST_COUNT TC%02d M%0d stalled_cycles: AW=%0d W=%0d B=%0d AR=%0d R=%0d",
               current_test_number,port_number, master_stalls[port_number][0], master_stalls[port_number][1], master_stalls[port_number][2], master_stalls[port_number][3], master_stalls[port_number][4]);
      $display("TEST_COUNT TC%02d S%0d accepted: AW=%0d W=%0d B=%0d AR=%0d R=%0d",
               current_test_number,port_number, slave_transfers[port_number][0], slave_transfers[port_number][1], slave_transfers[port_number][2], slave_transfers[port_number][3], slave_transfers[port_number][4]);
      $display("TEST_COUNT TC%02d S%0d stalled_cycles: AW=%0d W=%0d B=%0d AR=%0d R=%0d",
               current_test_number,port_number, slave_stalls[port_number][0], slave_stalls[port_number][1], slave_stalls[port_number][2], slave_stalls[port_number][3], slave_stalls[port_number][4]);
    end
    $display("TEST_SUMMARY TC%02d successful_B_checks=%0d successful_R_beat_checks=%0d (counts include any in-test setup traffic)",
             current_test_number,b_checks-initial_b_checks,r_checks-initial_r_checks);
    number_of_tests_passed++;
    $display("PASS TC%02d %s [%0.3f ns]",current_test_number,test_name,$realtime);
  endtask
  // Assert reset away from the sampling edge and check that all outgoing VALID signals clear.
  task automatic apply_reset();
    @(negedge ACLK);
    #1;
    ARESETn=0;
    $display("RESET_INFO [%0.3f ns] TC%02d ARESETn=0; hold for three rising edges",$realtime,current_test_number);
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) master_models[master_number].initialize_master_outputs();
    repeat (3) @(posedge ACLK);
    @(negedge ACLK);
    #1;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
      if (master_models[master_number].connected_interface.BVALID !== 0 || master_models[master_number].connected_interface.RVALID !== 0 ||
          slave_models[master_number].connected_interface.AWVALID !== 0 || slave_models[master_number].connected_interface.WVALID !== 0 || slave_models[master_number].connected_interface.ARVALID !== 0)
        $fatal(1,"Reset did not clear VALID outputs");
      $display("RESET_INFO [%0.3f ns] port=%0d expected all 0 actual M_BVALID=%b M_RVALID=%b S_AWVALID=%b S_WVALID=%b S_ARVALID=%b result=PASS",
               $realtime,master_number,master_models[master_number].connected_interface.BVALID,master_models[master_number].connected_interface.RVALID,
               slave_models[master_number].connected_interface.AWVALID,slave_models[master_number].connected_interface.WVALID,slave_models[master_number].connected_interface.ARVALID);
    end
    ARESETn=1;
    $display("RESET_INFO [%0.3f ns] TC%02d ARESETn=1; reset released",$realtime,current_test_number);
    repeat (2) @(posedge ACLK);
  endtask
  initial begin
    string waveform_file;
    if (!$value$plusargs("WAVEFILE=%s",waveform_file)) waveform_file="axi_interconnect.vcd";
    $dumpfile(waveform_file);
    $dumpvars(0,tb_axi_interconnect);
  end
  initial begin
    // Watchdog prevents an unaccepted request from leaving the simulation running indefinitely.
    #1000000;
    $fatal(1,"Global timeout: missing handshake or deadlock");
  end
  // Construct and connect the model objects before starting the clocked loops and directed tests.
  initial begin : test_sequence
    int expected_test_count;
    if ($test$plusargs("TESTCASE=")) begin
      if (!$value$plusargs("TESTCASE=%d",selected_test_number))
        $fatal(1,"TESTCASE must be an integer from 0 to 18");
    end
    if ($isunknown(selected_test_number) || selected_test_number<0 || selected_test_number>18)
      $fatal(1,"Invalid TESTCASE: %0d (use 0 for all or 1 through 18)",selected_test_number);
    expected_test_count=(selected_test_number==0) ? 18 : 1;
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
    // Every run initializes the model. Only TC01 counts this as a directed test.
    if (selected_test_number==0 || selected_test_number==1) start_test(1);
    else $display("SETUP TC%02d: initial reset",selected_test_number);
    apply_reset();
    if (selected_test_number==0 || selected_test_number==1) begin
      record_test_pass("Reset clears VALID outputs");
    end

    if (selected_test_number==0 || selected_test_number==2) begin
      start_test(2);
      // TC02: Exercise all sixteen routes with real memory readback.
      for (int master_number=0; master_number<4; master_number++) begin
        for (int slave_number=0; slave_number<4; slave_number++) begin
          master_models[master_number].write_burst(calculate_mapped_address(slave_number,4*master_number),transaction_id_type'(master_number),32'h1000+master_number*16+slave_number);
          master_models[master_number].read_burst(calculate_mapped_address(slave_number,4*master_number),transaction_id_type'(slave_number),32'h1000+master_number*16+slave_number);
        end
      end
      record_test_pass("All 16 master/slave routes");
    end

    if (selected_test_number==0 || selected_test_number==3) begin
      start_test(3);
      // TC03: Four independent slave ports accept requests concurrently.
      fork
        master_models[0].write_burst(32'h00000100,0,32'h1111);
        master_models[1].write_burst(32'h40000100,0,32'h2222);
        master_models[2].write_burst(32'h80000100,0,32'h3333);
        master_models[3].write_burst(32'hc0000100,0,32'h4444);
      join
      for (int slave_number=1; slave_number<4; slave_number++) begin
        if (slave_models[slave_number].last_write_address_accept_time != slave_models[0].last_write_address_accept_time) $fatal(1,"Writes not parallel");
        $display("CHECK_INFO TC03 AW parallel S%0d actual_time=%0d ns expected_S0_time=%0d ns result=PASS",slave_number,slave_models[slave_number].last_write_address_accept_time,slave_models[0].last_write_address_accept_time);
      end
      fork
        master_models[0].read_burst(32'h00000100,0,32'h1111);
        master_models[1].read_burst(32'h40000100,0,32'h2222);
        master_models[2].read_burst(32'h80000100,0,32'h3333);
        master_models[3].read_burst(32'hc0000100,0,32'h4444);
      join
      for (int slave_number=1; slave_number<4; slave_number++) begin
        if (slave_models[slave_number].last_read_address_accept_time != slave_models[0].last_read_address_accept_time) $fatal(1,"Reads not parallel");
        $display("CHECK_INFO TC03 AR parallel S%0d actual_time=%0d ns expected_S0_time=%0d ns result=PASS",slave_number,slave_models[slave_number].last_read_address_accept_time,slave_models[0].last_read_address_accept_time);
      end
      record_test_pass("Four concurrent independent slave routes");
    end

    if (selected_test_number==0 || selected_test_number==4) begin
      start_test(4);
      // TC04/05: Reset gives round-robin starting priority to master 0.
      apply_reset();
      fork
        master_models[0].write_burst(32'h00000100,0,32'h10);
        master_models[1].write_burst(32'h00000104,1,32'h11);
        master_models[2].write_burst(32'h00000108,2,32'h12);
        master_models[3].write_burst(32'h0000010c,3,32'h13);
      join
      if (slave_models[0].accepted_write_ids.size()!=4) $fatal(1,"Missing write grants");
      for (int master_number=0; master_number<4; master_number++) begin
        if (slave_models[0].accepted_write_ids[master_number]!==transaction_id_type'(master_number)) $fatal(1,"Write round-robin order");
        $display("CHECK_INFO TC04 AW grant_index=%0d expected_ID=%h actual_ID=%h result=PASS",master_number,transaction_id_type'(master_number),slave_models[0].accepted_write_ids[master_number]);
      end
      record_test_pass("Write round-robin contention");
    end

    if (selected_test_number==0 || selected_test_number==5) begin
      start_test(5);
      // TC05 normally reads the words written by TC04. Seed them through AXI when run alone.
      if (selected_test_number==5) begin
        $display("SETUP TC05: initialize four memory words");
        for (int master_number=0; master_number<4; master_number++)
          master_models[master_number].write_burst(calculate_mapped_address(0,'h100+4*master_number),transaction_id_type'(master_number),word_type'('h10+master_number));
      end
      fork
        master_models[0].read_burst(32'h00000100,0,32'h10);
        master_models[1].read_burst(32'h00000104,1,32'h11);
        master_models[2].read_burst(32'h00000108,2,32'h12);
        master_models[3].read_burst(32'h0000010c,3,32'h13);
      join
      if (slave_models[0].accepted_read_ids.size()!=4) $fatal(1,"Missing read grants");
      for (int master_number=0; master_number<4; master_number++) begin
        if (slave_models[0].accepted_read_ids[master_number]!==transaction_id_type'(master_number)) $fatal(1,"Read round-robin order");
        $display("CHECK_INFO TC05 AR grant_index=%0d expected_ID=%h actual_ID=%h result=PASS",master_number,transaction_id_type'(master_number),slave_models[0].accepted_read_ids[master_number]);
      end
      record_test_pass("Read round-robin contention");
    end

    if (selected_test_number==0 || selected_test_number==6) begin
      start_test(6);
      // TC06: INCR and maximum length encoded by four-bit AxLEN.
      master_models[0].write_burst(32'h40000200,5,32'h100,16,INCR);
      master_models[0].read_burst(32'h40000200,5,32'h100,16,INCR);
      for (int beat_number=0; beat_number<16; beat_number++)
        master_models[1].read_burst(32'h40000200+word_type'(4*beat_number),6,32'h100+word_type'(beat_number));
      record_test_pass("16-beat INCR burst and individual address checks");
    end

    if (selected_test_number==0 || selected_test_number==7) begin
      start_test(7);
      // TC07: FIXED writes overwrite the same address, final data is 0x203.
      master_models[0].write_burst(32'h80000200,7,32'h200,4,FIXED);
      master_models[1].read_burst(32'h80000200,7,32'h203,4,FIXED);
      master_models[1].read_burst(32'h80000204,8,0);
      record_test_pass("FIXED burst address stays constant");
    end

    if (selected_test_number==0 || selected_test_number==8) begin
      start_test(8);
      // TC08: WRAP starts at 0x32c then 0x320, 0x324, 0x328.
      master_models[2].write_burst(32'hc000032c,9,32'h300,4,WRAP);
      master_models[2].read_burst(32'hc000032c,9,32'h300,4,WRAP);
      master_models[3].read_burst(32'hc0000320,9,32'h301);
      master_models[3].read_burst(32'hc0000324,9,32'h302);
      master_models[3].read_burst(32'hc0000328,9,32'h303);
      master_models[3].read_burst(32'hc000032c,9,32'h300);
      record_test_pass("WRAP burst address boundary");
    end

    if (selected_test_number==0 || selected_test_number==9) begin
      start_test(9);
      // TC09: WSTRB=0101 changes only bytes 0 and 2.
      master_models[0].write_burst(32'h00000400,2,32'h11223344);
      master_models[0].write_burst(32'h00000400,2,32'haabbccdd,1,INCR,4'b0101);
      master_models[0].read_burst(32'h00000400,2,32'h11bb33dd);
      record_test_pass("WSTRB byte enables");
    end

    if (selected_test_number==0 || selected_test_number==10) begin
      start_test(10);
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
    end

    if (selected_test_number==0 || selected_test_number==11) begin
      start_test(11);
      // TC11: All defined address sideband bits travel unchanged.
      master_models[1].send_write_address(32'h80000400,8,1,INCR,2'b10,4'ha,3'b101);
      master_models[1].send_write_data(32'hface1234);
      master_models[1].receive_and_check_write_response(8);
      if (slave_models[2].write_command.lock_attribute!==2'b10 || slave_models[2].write_command.cache_attribute!==4'ha ||
          slave_models[2].write_command.protection_attribute!==3'b101) $fatal(1,"AW sideband mismatch");
      $display("CHECK_INFO TC11 AW expected LOCK/CACHE/PROT=10/1010/101 actual=%02b/%04b/%03b result=PASS",slave_models[2].write_command.lock_attribute,slave_models[2].write_command.cache_attribute,slave_models[2].write_command.protection_attribute);
      master_models[1].send_read_address(32'h80000400,7,1,INCR,2'b01,4'h5,3'b011);
      master_models[1].receive_and_check_read_data(7,32'hface1234,1);
      if (slave_models[2].read_command.lock_attribute!==2'b01 || slave_models[2].read_command.cache_attribute!==4'h5 ||
          slave_models[2].read_command.protection_attribute!==3'b011) $fatal(1,"AR sideband mismatch");
      $display("CHECK_INFO TC11 AR expected LOCK/CACHE/PROT=01/0101/011 actual=%02b/%04b/%03b result=PASS",slave_models[2].read_command.lock_attribute,slave_models[2].read_command.cache_attribute,slave_models[2].read_command.protection_attribute);
      record_test_pass("LOCK/CACHE/PROT routing");
    end

    if (selected_test_number==0 || selected_test_number==12) begin
      start_test(12);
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
        $display("CHECK_INFO TC12 expected each stall count > 0; actual AW=%0d W=%0d AR=%0d B=%0d R=%0d result=PASS",
                 write_address_stall_count[1]-previous_write_address_stalls,write_data_stall_count[1]-previous_write_data_stalls,
                 read_address_stall_count[1]-previous_read_address_stalls,write_response_stall_count[0]-previous_write_response_stalls,read_data_stall_count[0]-previous_read_data_stalls);
      end
      record_test_pass("Five-channel backpressure and stability assertions");
    end

    if (selected_test_number==0 || selected_test_number==13) begin
      start_test(13);
      // TC13: Independent read and write paths, same slave, different addresses.
      master_models[1].write_burst(32'h00000500,4,32'habcdef01);
      fork
        master_models[1].write_burst(32'h00000504,4,32'habcdef02);
        master_models[1].read_burst(32'h00000500,4,32'habcdef01);
      join
      master_models[1].read_burst(32'h00000504,4,32'habcdef02);
      record_test_pass("Simultaneous read/write with same numeric ID");
    end

    if (selected_test_number==0 || selected_test_number==14) begin
      start_test(14);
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
    end

    if (selected_test_number==0 || selected_test_number==15) begin
      start_test(15);
      // TC15 normally reads the two words written by TC14.
      if (selected_test_number==15) begin
        $display("SETUP TC15: initialize both slave memories");
        master_models[0].write_burst(32'h00000600,1,32'h11110000);
        master_models[0].write_burst(32'h40000600,2,32'h22220000);
      end
      // TC15: Different-ID read completion order can differ from issue order.
      slave_models[0].read_response_delay=45;
      master_models[0].send_read_address(32'h00000600,1);
      master_models[0].send_read_address(32'h40000600,2);
      master_models[0].receive_and_check_read_data(2,32'h22220000,1);
      master_models[0].receive_and_check_read_data(1,32'h11110000,1);
      slave_models[0].read_response_delay=0;
      record_test_pass("Outstanding reads and out-of-order R responses");
    end

    if (selected_test_number==0 || selected_test_number==16) begin
      start_test(16);
      // The final per-master read in TC16 uses a word originally written by TC14.
      if (selected_test_number==16) begin
        $display("SETUP TC16: initialize address 0x00000600");
        master_models[0].write_burst(32'h00000600,1,32'h11110000);
      end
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
        $display("CHECK_INFO TC16 same-ID ordering: expected prior S1 AW count=%0d actual=%0d result=PASS",previous_slave1_writes,slave_models[1].accepted_write_ids.size());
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
    end

    if (selected_test_number==0 || selected_test_number==17) begin
      start_test(17);
      // TC17: Error response from the slave, beyond the implemented memory.
      master_models[0].send_write_address(32'h00001000,3);
      master_models[0].send_write_data(32'h0);
      master_models[0].receive_and_check_write_response(3,SLVERR);
      record_test_pass("BRESP error propagation");
    end

    if (selected_test_number==0 || selected_test_number==18) begin
      start_test(18);
      // Recreate the pre-reset memory word from TC16 for a standalone reset test.
      if (selected_test_number==18) begin
        $display("SETUP TC18: initialize the address of the pending read");
        master_models[0].write_burst(32'h00000604,6,32'h33330000);
      end
      // TC18: Reset discards outstanding transactions and clears slave memory.
      slave_models[0].read_response_delay=100;
      master_models[0].send_read_address(32'h00000604,6);
      repeat (5) @(posedge ACLK);
      apply_reset();
      slave_models[0].read_response_delay=0;
      master_models[0].write_burst(32'h00000604,6,32'h77778888);
      master_models[0].read_burst(32'h00000604,6,32'h77778888);
      record_test_pass("Reset during pending transaction and recovery");
    end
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
      $display("CHECK_INFO final port=%0d all five queues empty; write/read FSMs idle result=PASS",master_number);
    end
    // Check the selected run count, keeping the original full-regression PASS marker.
    if (number_of_tests_passed != expected_test_count) $fatal(1,"Incomplete test run");
    if (selected_test_number!=0) $display("SELECTED_TEST=TC%02d",selected_test_number);
    $display("TEST_RESULT=PASS SV_TESTS=%0d/%0d",number_of_tests_passed,expected_test_count);
    if (selected_test_number==0) current_test_number=19;
    $dumpflush;
    $finish;
  end
endmodule

