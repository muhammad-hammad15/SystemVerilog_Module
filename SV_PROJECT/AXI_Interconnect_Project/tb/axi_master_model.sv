// The master model generates AXI requests and compares the received response with expected values.
class axi_master_model;
  virtual axi_master_if connected_interface;
  int master_number;
  int unsigned write_response_checks=0, read_data_checks=0;
  // Save the interface handle and the master number used in error messages.
  function new(virtual axi_master_if interface_handle, int number);
    connected_interface=interface_handle;
    master_number=number;
  endfunction
  // Clear request VALID and response READY signals before starting traffic.
  function void initialize_master_outputs();
    connected_interface.AWVALID=0;
    connected_interface.AWID=0;
    connected_interface.AWADDR=0;
    connected_interface.AWLEN=0;
    connected_interface.AWBURST=0;
    connected_interface.AWLOCK=0;
    connected_interface.AWCACHE=0;
    connected_interface.AWPROT=0;
    connected_interface.WVALID=0;
    connected_interface.WDATA=0;
    connected_interface.WSTRB=0;
    connected_interface.WLAST=0;
    connected_interface.ARVALID=0;
    connected_interface.ARID=0;
    connected_interface.ARADDR=0;
    connected_interface.ARLEN=0;
    connected_interface.ARBURST=0;
    connected_interface.ARLOCK=0;
    connected_interface.ARCACHE=0;
    connected_interface.ARPROT=0;
    connected_interface.BREADY=0;
    connected_interface.RREADY=0;
  endfunction
  // Drive AW fields at a falling edge and keep them unchanged until AWREADY is sampled high.
  task send_write_address(word_type address, transaction_id_type transaction_id, int number_of_beats=1, logic [1:0] burst_type=INCR,
               logic [1:0] lock_value=0, logic [3:0] cache_value=0, logic [2:0] protection_value=0);
    if (number_of_beats<1 || number_of_beats>16) $fatal(1,"Invalid AW burst length");
    @(negedge connected_interface.ACLK);
    connected_interface.AWADDR=address;
    connected_interface.AWID=transaction_id;
    connected_interface.AWLEN=4'(number_of_beats-1);
    connected_interface.AWBURST=burst_type;
    connected_interface.AWLOCK=lock_value;
    connected_interface.AWCACHE=cache_value;
    connected_interface.AWPROT=protection_value;
    connected_interface.AWVALID=1;
    do begin @(posedge connected_interface.ACLK);
    end while (!connected_interface.AWREADY);
    @(negedge connected_interface.ACLK);
    connected_interface.AWVALID=0;
  endtask
  // Send one W beat; the strobe selects bytes and the last flag identifies the final beat.
  task send_write_data(word_type data, bit last_beat=1, logic [3:0] byte_strobe=4'hf);
    @(negedge connected_interface.ACLK);
    connected_interface.WDATA=data;
    connected_interface.WSTRB=byte_strobe;
    connected_interface.WLAST=last_beat;
    connected_interface.WVALID=1;
    do begin @(posedge connected_interface.ACLK);
    end while (!connected_interface.WREADY);
    @(negedge connected_interface.ACLK);
    connected_interface.WVALID=0;
  endtask
  // Send the AR command independently of the write channels.
  task send_read_address(word_type address, transaction_id_type transaction_id, int number_of_beats=1, logic [1:0] burst_type=INCR,
               logic [1:0] lock_value=0, logic [3:0] cache_value=0, logic [2:0] protection_value=0);
    if (number_of_beats<1 || number_of_beats>16) $fatal(1,"Invalid AR burst length");
    @(negedge connected_interface.ACLK);
    connected_interface.ARADDR=address;
    connected_interface.ARID=transaction_id;
    connected_interface.ARLEN=4'(number_of_beats-1);
    connected_interface.ARBURST=burst_type;
    connected_interface.ARLOCK=lock_value;
    connected_interface.ARCACHE=cache_value;
    connected_interface.ARPROT=protection_value;
    connected_interface.ARVALID=1;
    do begin @(posedge connected_interface.ACLK);
    end while (!connected_interface.ARREADY);
    @(negedge connected_interface.ACLK);
    connected_interface.ARVALID=0;
  endtask
  // Assert BREADY, wait for BVALID, and compare BID and BRESP with the expected response.
  task receive_and_check_write_response(transaction_id_type expected_id, logic [1:0] expected_response=OKAY);
    @(negedge connected_interface.ACLK);
    connected_interface.BREADY=1;
    do begin @(posedge connected_interface.ACLK);
    end while (!connected_interface.BVALID);
    $display("CHECK_INFO [%0.3f ns] M%0d B expected BID=%h BRESP=%b actual BID=%h BRESP=%b result=%s",
             $realtime,master_number,expected_id,expected_response,connected_interface.BID,connected_interface.BRESP,
             (connected_interface.BID !== expected_id || connected_interface.BRESP !== expected_response) ? "FAIL" : "PASS");
    if (connected_interface.BID !== expected_id || connected_interface.BRESP !== expected_response)
      $fatal(1,"M%0d B mismatch: ID %h/%h RESP %h/%h",master_number,connected_interface.BID,expected_id,connected_interface.BRESP,expected_response);
    write_response_checks++;
    @(negedge connected_interface.ACLK);
    connected_interface.BREADY=0;
  endtask
  // Assert RREADY, wait for RVALID, and check RID, RDATA and RLAST for the current beat.
  task receive_and_check_read_data(transaction_id_type expected_id, word_type expected_data, bit expected_last);
    @(negedge connected_interface.ACLK);
    connected_interface.RREADY=1;
    do begin @(posedge connected_interface.ACLK);
    end while (!connected_interface.RVALID);
    $display("CHECK_INFO [%0.3f ns] M%0d R expected RID=%h RDATA=%08h RLAST=%b actual RID=%h RDATA=%08h RLAST=%b result=%s",
             $realtime,master_number,expected_id,expected_data,expected_last,connected_interface.RID,connected_interface.RDATA,connected_interface.RLAST,
             (connected_interface.RID !== expected_id || connected_interface.RDATA !== expected_data || connected_interface.RLAST !== expected_last) ? "FAIL" : "PASS");
    if (connected_interface.RID !== expected_id || connected_interface.RDATA !== expected_data || connected_interface.RLAST !== expected_last)
      $fatal(1,"M%0d R mismatch: ID %h/%h DATA %h/%h LAST %b/%b",master_number,connected_interface.RID,expected_id,connected_interface.RDATA,expected_data,connected_interface.RLAST,expected_last);
    read_data_checks++;
    @(negedge connected_interface.ACLK);
    connected_interface.RREADY=0;
  endtask
  // Send AW and W independently; both tasks obey their individual handshakes.
  // Use concurrent AW and W tasks, then check the single write response for the entire burst.
  task write_burst(word_type address, transaction_id_type transaction_id, word_type first_data, int number_of_beats=1,
                   logic [1:0] burst_type=INCR, logic [3:0] byte_strobe=4'hf);
    fork
      send_write_address(address,transaction_id,number_of_beats,burst_type);
      begin
        for (int beat_number=0; beat_number<number_of_beats; beat_number++) send_write_data(first_data+word_type'(beat_number),beat_number==number_of_beats-1,byte_strobe);
      end
    join
    receive_and_check_write_response(transaction_id);
  endtask
  // Send a read command and verify each data beat; FIXED reads expect the same final stored word.
  task read_burst(word_type address, transaction_id_type transaction_id, word_type first_data, int number_of_beats=1,
                  logic [1:0] burst_type=INCR);
    send_read_address(address,transaction_id,number_of_beats,burst_type);
    for (int beat_number=0; beat_number<number_of_beats; beat_number++)
      receive_and_check_read_data(transaction_id,first_data+((burst_type==FIXED)?0:word_type'(beat_number)),beat_number==number_of_beats-1);
  endtask
endclass

