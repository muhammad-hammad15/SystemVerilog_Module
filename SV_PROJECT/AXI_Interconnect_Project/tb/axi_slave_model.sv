// The slave model provides memory storage, burst address calculation, byte enables and response generation.
class axi_slave_model;
  virtual axi_slave_if connected_interface;
  // Each slave has a 4 KiB memory, addressed by the low 30 address bits.
  word_type memory[1024];
  address_packet write_command, read_command;
  word_type write_address, read_address, read_value;
  int remaining_write_beats, remaining_read_beats;
  bit write_in_progress, read_in_progress, write_response_pending, read_data_pending;
  logic [1:0] response_code;
  int remaining_write_response_delay, remaining_read_response_delay;
  // Testbench controls, not extra AXI interface signals.
  bit block_write_address, block_write_data, block_read_address;
  int write_response_delay, read_response_delay;
  transaction_id_type accepted_write_ids[$], accepted_read_ids[$];
  time last_write_address_accept_time, last_read_address_accept_time;

  // Connect the memory model to its slave interface and initialize the testbench delay controls.
  function new(virtual axi_slave_if interface_handle);
    connected_interface = interface_handle;
    block_write_address=0;
    block_write_data=0;
    block_read_address=0;
    write_response_delay=0;
    read_response_delay=0;
    reset_state();
  endfunction
  // Clear memory and pending responses; reset transaction counters and acceptance history.
  function void reset_state();
    foreach (memory[memory_word_number]) memory[memory_word_number]=0;
    write_in_progress=0;
    read_in_progress=0;
    write_response_pending=0;
    read_data_pending=0;
    write_command='0;
    read_command='0;
    write_address=0;
    read_address=0;
    read_value=0;
    remaining_write_beats=0;
    remaining_read_beats=0;
    response_code=OKAY;
    remaining_write_response_delay=0;
    remaining_read_response_delay=0;
    accepted_write_ids.delete();
    accepted_read_ids.delete();
    last_write_address_accept_time=0;
    last_read_address_accept_time=0;
  endfunction
  // Only the first 4 KiB of the selected region is backed by memory. Full-word addresses must be aligned.
  function bit is_address_in_memory(word_type address);
    return address[29:0] < 4096 && address[1:0] == 0;
  endfunction
  // Reject unsupported alignment, reserved burst type, illegal WRAP length and INCR crossing a 4 KiB boundary.
  function void validate_burst_command(address_packet command);
    if (command.address[1:0] != 0 || command.burst_type == 2'b11)
      $fatal(1,"Unsupported unaligned address or reserved burst type");
    if (command.burst_type == WRAP && !(command.burst_length inside {1,3,7,15}))
      $fatal(1,"WRAP requires 2, 4, 8 or 16 beats");
    if (command.burst_type == INCR && int'(command.address[11:0]) + (int'(command.burst_length)+1)*4 > 4096)
      $fatal(1,"Burst crosses a 4 KiB boundary");
  endfunction
  // Process accepted commands and data beats, update memory and prepare the next response.
  function void sample_slave_handshakes();
    if (connected_interface.BVALID && connected_interface.BREADY) write_response_pending=0;
    if (connected_interface.RVALID && connected_interface.RREADY) begin
      $display("MEMORY_INFO [%0.3f ns] S%0d READ addr=%08h ID=%h DATA=%08h LAST=%b",
               $realtime,read_address[31:30],read_address,connected_interface.RID,connected_interface.RDATA,connected_interface.RLAST);
      read_data_pending=0;
      remaining_read_beats--;
      if (remaining_read_beats == 0) read_in_progress=0;
      else read_address=calculate_next_burst_address(read_address,read_command);
    end
    if (connected_interface.AWVALID && connected_interface.AWREADY) begin
      write_command.transaction_id=connected_interface.AWID;
      write_command.address=connected_interface.AWADDR;
      write_command.burst_length=connected_interface.AWLEN;
      write_command.burst_type=connected_interface.AWBURST;
      write_command.lock_attribute=connected_interface.AWLOCK;
      write_command.cache_attribute=connected_interface.AWCACHE;
      write_command.protection_attribute=connected_interface.AWPROT;
      validate_burst_command(write_command);
      write_address=connected_interface.AWADDR;
      remaining_write_beats=int'(connected_interface.AWLEN)+1;
      write_in_progress=1;
      response_code=OKAY;
      accepted_write_ids.push_back(connected_interface.AWID);
      last_write_address_accept_time=$time;
    end
    if (connected_interface.WVALID && connected_interface.WREADY) begin
      if (connected_interface.WLAST !== (remaining_write_beats == 1)) $fatal(1,"Slave WLAST mismatch");
      // Apply WSTRB byte by byte so disabled byte lanes preserve their previous contents.
      if (is_address_in_memory(write_address)) begin
        $display("MEMORY_INFO [%0.3f ns] S%0d WRITE addr=%08h ID=%h OLD=%08h WDATA=%08h WSTRB=%04b",
                 $realtime,write_address[31:30],write_address,write_command.transaction_id,memory[write_address[11:2]],connected_interface.WDATA,connected_interface.WSTRB);
        for (int byte_number=0; byte_number<4; byte_number++)
          if (connected_interface.WSTRB[byte_number])
            memory[write_address[11:2]][8*byte_number +: 8]=connected_interface.WDATA[8*byte_number +: 8];
        $display("MEMORY_INFO [%0.3f ns] S%0d WRITE addr=%08h NEW=%08h",
                 $realtime,write_address[31:30],write_address,memory[write_address[11:2]]);
      end else begin
        response_code=SLVERR;
        $display("MEMORY_INFO [%0.3f ns] S%0d WRITE addr=%08h outside implemented memory; BRESP=SLVERR",
                 $realtime,write_address[31:30],write_address);
      end
      remaining_write_beats--;
      // Generate a single B response only after the last write beat.
      if (remaining_write_beats==0) begin
        write_in_progress=0;
        write_response_pending=1;
        remaining_write_response_delay=write_response_delay;
      end else write_address=calculate_next_burst_address(write_address,write_command);
    end
    if (connected_interface.ARVALID && connected_interface.ARREADY) begin
      read_command.transaction_id=connected_interface.ARID;
      read_command.address=connected_interface.ARADDR;
      read_command.burst_length=connected_interface.ARLEN;
      read_command.burst_type=connected_interface.ARBURST;
      read_command.lock_attribute=connected_interface.ARLOCK;
      read_command.cache_attribute=connected_interface.ARCACHE;
      read_command.protection_attribute=connected_interface.ARPROT;
      validate_burst_command(read_command);
      read_address=connected_interface.ARADDR;
      remaining_read_beats=int'(connected_interface.ARLEN)+1;
      read_in_progress=1;
      remaining_read_response_delay=read_response_delay;
      accepted_read_ids.push_back(connected_interface.ARID);
      last_read_address_accept_time=$time;
    end
    if (remaining_write_response_delay>0) remaining_write_response_delay--;
    if (remaining_read_response_delay>0) remaining_read_response_delay--;
    // Latch the payload once, then keep it unchanged during R backpressure.
    // Fetch the next word once and retain it until the R handshake.
    if (read_in_progress && !read_data_pending && remaining_read_response_delay==0) begin
      read_value = is_address_in_memory(read_address) ? memory[read_address[11:2]] : 32'b0;
      read_data_pending=1;
    end
  endfunction
  // Drive READY according to the current transaction state and hold pending response payloads stable.
  function void drive_slave_interface_outputs();
    connected_interface.AWREADY=0;
    connected_interface.WREADY=0;
    connected_interface.ARREADY=0;
    connected_interface.BVALID=0;
    connected_interface.BID=0;
    connected_interface.BRESP=0;
    connected_interface.RVALID=0;
    connected_interface.RID=0;
    connected_interface.RDATA=0;
    connected_interface.RLAST=0;
    if (connected_interface.ARESETn) begin
      connected_interface.AWREADY=!write_in_progress && !write_response_pending && !block_write_address;
      connected_interface.WREADY=write_in_progress && !block_write_data;
      connected_interface.ARREADY=!read_in_progress && !block_read_address;
      if (write_response_pending && remaining_write_response_delay==0) begin
        connected_interface.BVALID=1;
        connected_interface.BID=write_command.transaction_id;
        connected_interface.BRESP=response_code;
      end
      if (read_data_pending) begin
        connected_interface.RVALID=1;
        connected_interface.RID=read_command.transaction_id;
        connected_interface.RDATA=read_value;
        connected_interface.RLAST=(remaining_read_beats==1);
      end
    end
  endfunction
  // Use the live clock on the virtual interface for continuous sampling and output updates.
  task run_clocked_model();
    reset_state();
    drive_slave_interface_outputs();
    forever begin
      @(posedge connected_interface.ACLK);
      if (!connected_interface.ARESETn) reset_state();
      else sample_slave_handshakes();
      @(negedge connected_interface.ACLK);
      drive_slave_interface_outputs();
    end
  endtask
endclass

