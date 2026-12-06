// The interconnect captures requests, selects a slave, arbitrates contention and routes responses to the originating master.
class axi_interconnect;
  // Live interface handles, not copies of clock/reset values.
  virtual axi_master_if master_interfaces[NUMBER_OF_PORTS];
  virtual axi_slave_if slave_interfaces[NUMBER_OF_PORTS];
  master_buffer master_buffers[NUMBER_OF_PORTS];
  slave_port_state slave_ports[NUMBER_OF_PORTS];
  address_decoder slave_address_decoder;
  id_tracker transaction_id_tracker;

  // Create one buffer and one port-state object for each master/slave index.
  function new();
    slave_address_decoder = new();
    transaction_id_tracker = new();
    for (int port_number=0; port_number<NUMBER_OF_PORTS; port_number++) begin
      master_buffers[port_number] = new();
      slave_ports[port_number] = new();
    end
    reset_state();
  endfunction
  // Store virtual interface handles; the clock and reset remain connected to the actual interface instances.
  function void connect_interfaces(int port_number, virtual axi_master_if master_interface,
                         virtual axi_slave_if slave_interface);
    master_interfaces[port_number] = master_interface;
    slave_interfaces[port_number] = slave_interface;
  endfunction
  // Discard queued transactions, release active IDs and restore the arbitration priority.
  function void reset_state();
    transaction_id_tracker.reset_state();
    for (int port_number=0; port_number<NUMBER_OF_PORTS; port_number++) begin
      master_buffers[port_number].reset_state();
      slave_ports[port_number].reset_state();
    end
  endfunction

  // STEP 1: Retire responses only when the original master accepts them.
  // A B handshake completes a write. A read ID is released only after the final R beat is accepted.
  function void complete_accepted_master_responses();
    write_response write_response_packet;
    read_response read_response_packet;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
      if (master_interfaces[master_number].BVALID && master_interfaces[master_number].BREADY) begin
        write_response_packet = master_buffers[master_number].write_responses.pop_front();
        transaction_id_tracker.release_write_id(master_number, write_response_packet.transaction_id);
      end
      if (master_interfaces[master_number].RVALID && master_interfaces[master_number].RREADY) begin
        read_response_packet = master_buffers[master_number].read_responses.pop_front();
        if (read_response_packet.last_beat) transaction_id_tracker.release_read_id(master_number, read_response_packet.transaction_id);
      end
    end
  endfunction

  // STEP 2: Sample transfers on the slave-facing interfaces.
  // Advance each slave state only on VALID/READY handshakes. Owner information determines the response destination.
  function void process_slave_handshakes();
    int master_number;
    write_packet write_data_packet;
    write_response write_response_packet;
    read_response read_response_packet;
    for (int slave_number=0; slave_number<NUMBER_OF_PORTS; slave_number++) begin
      // Track the write channel sequence independently of the read path.
      case (slave_ports[slave_number].write_state)
        WRITE_ADDRESS: if (slave_interfaces[slave_number].AWVALID && slave_interfaces[slave_number].AWREADY)
          slave_ports[slave_number].write_state = WRITE_DATA;
        WRITE_DATA: if (slave_interfaces[slave_number].WVALID && slave_interfaces[slave_number].WREADY) begin
          master_number = slave_ports[slave_number].write_owner;
          write_data_packet = master_buffers[master_number].write_data.pop_front();
          if (write_data_packet.last_beat !== (slave_ports[slave_number].remaining_write_beats == 1))
            $fatal(1, "Incorrect WLAST on master %0d", master_number);
          slave_ports[slave_number].remaining_write_beats--;
          if (write_data_packet.last_beat) begin
            // The final write beat releases the master data route, while the slave owner stays until B.
          master_buffers[master_number].write_destination = -1;
            slave_ports[slave_number].write_state = WRITE_RESPONSE;
          end
        end
        WRITE_RESPONSE: if (slave_interfaces[slave_number].BVALID && slave_interfaces[slave_number].BREADY) begin
          master_number = slave_ports[slave_number].write_owner;
          write_response_packet.transaction_id = slave_interfaces[slave_number].BID;
          write_response_packet.response = slave_interfaces[slave_number].BRESP;
          if (write_response_packet.transaction_id !== slave_ports[slave_number].write_command.transaction_id) $fatal(1, "Unexpected BID at slave %0d", slave_number);
          // Store the response in the originating master queue; the slave can now accept another write.
          master_buffers[master_number].write_responses.push_back(write_response_packet);
          slave_ports[slave_number].write_state = WRITE_IDLE;
          slave_ports[slave_number].write_owner = -1;
        end
        default: ;
      endcase
      case (slave_ports[slave_number].read_state)
        READ_ADDRESS: if (slave_interfaces[slave_number].ARVALID && slave_interfaces[slave_number].ARREADY)
          slave_ports[slave_number].read_state = READ_DATA;
        READ_DATA: if (slave_interfaces[slave_number].RVALID && slave_interfaces[slave_number].RREADY) begin
          master_number = slave_ports[slave_number].read_owner;
          read_response_packet.transaction_id = slave_interfaces[slave_number].RID;
          read_response_packet.data = slave_interfaces[slave_number].RDATA;
          read_response_packet.last_beat = slave_interfaces[slave_number].RLAST;
          if (read_response_packet.transaction_id !== slave_ports[slave_number].read_command.transaction_id) $fatal(1, "Unexpected RID at slave %0d", slave_number);
          if (read_response_packet.last_beat !== (slave_ports[slave_number].remaining_read_beats == 1)) $fatal(1, "Unexpected RLAST at slave %0d", slave_number);
          slave_ports[slave_number].remaining_read_beats--;
          // Buffer each read beat in order; RLAST releases the slave read port.
          master_buffers[master_number].read_responses.push_back(read_response_packet);
          if (read_response_packet.last_beat) begin
            slave_ports[slave_number].read_state = READ_IDLE;
            slave_ports[slave_number].read_owner = -1;
          end
        end
        default: ;
      endcase
    end
  endfunction

  // STEP 3: Capture each incoming channel independently into a FIFO.
  // The AW, W and AR channels are independent; write data can enter its queue before its address arrives.
  function void buffer_master_requests();
    address_packet address_command;
    write_packet write_data_packet;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
      if (master_interfaces[master_number].AWVALID && master_interfaces[master_number].AWREADY) begin
        address_command.transaction_id=master_interfaces[master_number].AWID;
        address_command.address=master_interfaces[master_number].AWADDR;
        address_command.burst_length=master_interfaces[master_number].AWLEN;
        address_command.burst_type=master_interfaces[master_number].AWBURST;
        address_command.lock_attribute=master_interfaces[master_number].AWLOCK;
        address_command.cache_attribute=master_interfaces[master_number].AWCACHE;
        address_command.protection_attribute=master_interfaces[master_number].AWPROT;
        master_buffers[master_number].write_addresses.push_back(address_command);
      end
      if (master_interfaces[master_number].WVALID && master_interfaces[master_number].WREADY) begin
        write_data_packet.data=master_interfaces[master_number].WDATA;
        write_data_packet.byte_strobe=master_interfaces[master_number].WSTRB;
        write_data_packet.last_beat=master_interfaces[master_number].WLAST;
        master_buffers[master_number].write_data.push_back(write_data_packet);
      end
      if (master_interfaces[master_number].ARVALID && master_interfaces[master_number].ARREADY) begin
        address_command.transaction_id=master_interfaces[master_number].ARID;
        address_command.address=master_interfaces[master_number].ARADDR;
        address_command.burst_length=master_interfaces[master_number].ARLEN;
        address_command.burst_type=master_interfaces[master_number].ARBURST;
        address_command.lock_attribute=master_interfaces[master_number].ARLOCK;
        address_command.cache_attribute=master_interfaces[master_number].ARCACHE;
        address_command.protection_attribute=master_interfaces[master_number].ARPROT;
        master_buffers[master_number].read_addresses.push_back(address_command);
      end
    end
  endfunction

  // STEP 4: Decode head requests, arbitrate independently for each slave,
  // and retain the selected packet and owner until its transfer completes.
  // Inspect the oldest address of each master. Reserve a slave and preserve its owner until the transaction completes.
  function void decode_and_arbitrate_addresses();
    bit [NUMBER_OF_PORTS-1:0] requesting_masters;
    address_packet address_command;
    int selected_master;
    for (int slave_number=0; slave_number<NUMBER_OF_PORTS; slave_number++) begin
      if (slave_ports[slave_number].write_state == WRITE_IDLE) begin
        requesting_masters = '0;
        for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
          if (master_buffers[master_number].write_addresses.size() != 0 && master_buffers[master_number].write_destination == -1) begin
            address_command = master_buffers[master_number].write_addresses[0];
            requesting_masters[master_number] = slave_address_decoder.select_slave_from_address(address_command.address) == slave_number && transaction_id_tracker.is_write_id_available(master_number, address_command.transaction_id);
          end
        end
        // An eligible master must target this slave and have an available transaction ID.
        selected_master = slave_ports[slave_number].write_arbiter.select_requesting_master(requesting_masters);
        if (selected_master != -1) begin
          address_command = master_buffers[selected_master].write_addresses.pop_front();
          // Save the full command so the address remains stable when AWREADY is low.
          slave_ports[slave_number].write_command = address_command;
          slave_ports[slave_number].write_owner = selected_master;
          slave_ports[slave_number].remaining_write_beats = int'(address_command.burst_length)+1;
          slave_ports[slave_number].write_state = WRITE_ADDRESS;
          // W has no transaction ID; the saved destination binds data to the selected AW command.
          master_buffers[selected_master].write_destination = slave_number;
          transaction_id_tracker.mark_write_id_busy(selected_master,address_command.transaction_id);
          slave_ports[slave_number].write_arbiter.advance_arbitration_priority(selected_master);
        end
      end
      if (slave_ports[slave_number].read_state == READ_IDLE) begin
        requesting_masters = '0;
        for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
          if (master_buffers[master_number].read_addresses.size() != 0) begin
            address_command = master_buffers[master_number].read_addresses[0];
            requesting_masters[master_number] = slave_address_decoder.select_slave_from_address(address_command.address) == slave_number && transaction_id_tracker.is_read_id_available(master_number,address_command.transaction_id);
          end
        end
        // Read arbitration has its own priority pointer and can operate during a write.
        selected_master = slave_ports[slave_number].read_arbiter.select_requesting_master(requesting_masters);
        if (selected_master != -1) begin
          address_command = master_buffers[selected_master].read_addresses.pop_front();
          slave_ports[slave_number].read_command = address_command;
          slave_ports[slave_number].read_owner = selected_master;
          slave_ports[slave_number].remaining_read_beats = int'(address_command.burst_length)+1;
          slave_ports[slave_number].read_state = READ_ADDRESS;
          transaction_id_tracker.mark_read_id_busy(selected_master,address_command.transaction_id);
          slave_ports[slave_number].read_arbiter.advance_arbitration_priority(selected_master);
        end
      end
    end
  endfunction

  // Outputs change only on the falling edge, away from sampling edges.
  // Queue capacity determines request READY; the oldest response stays visible until the master accepts it.
  function void drive_master_interface_outputs();
    write_response write_response_packet;
    read_response read_response_packet;
    for (int master_number=0; master_number<NUMBER_OF_PORTS; master_number++) begin
      master_interfaces[master_number].AWREADY = 0;
      master_interfaces[master_number].WREADY = 0;
      master_interfaces[master_number].ARREADY = 0;
      master_interfaces[master_number].BVALID = 0;
      master_interfaces[master_number].BID = 0;
      master_interfaces[master_number].BRESP = 0;
      master_interfaces[master_number].RVALID = 0;
      master_interfaces[master_number].RID = 0;
      master_interfaces[master_number].RDATA = 0;
      master_interfaces[master_number].RLAST = 0;
      if (master_interfaces[master_number].ARESETn) begin
        master_interfaces[master_number].AWREADY = master_buffers[master_number].write_addresses.size() < ADDRESS_QUEUE_DEPTH;
        master_interfaces[master_number].WREADY = master_buffers[master_number].write_data.size() < WRITE_DATA_QUEUE_DEPTH;
        master_interfaces[master_number].ARREADY = master_buffers[master_number].read_addresses.size() < ADDRESS_QUEUE_DEPTH;
        // Present the oldest response without removing it; removal occurs on the next handshake.
        if (master_buffers[master_number].write_responses.size() != 0) begin
          write_response_packet = master_buffers[master_number].write_responses[0];
          master_interfaces[master_number].BVALID=1;
          master_interfaces[master_number].BID=write_response_packet.transaction_id;
          master_interfaces[master_number].BRESP=write_response_packet.response;
        end
        if (master_buffers[master_number].read_responses.size() != 0) begin
          read_response_packet = master_buffers[master_number].read_responses[0];
          master_interfaces[master_number].RVALID=1;
          master_interfaces[master_number].RID=read_response_packet.transaction_id;
          master_interfaces[master_number].RDATA=read_response_packet.data;
          master_interfaces[master_number].RLAST=read_response_packet.last_beat;
        end
      end
    end
  endfunction

  // Drive the saved command or the oldest write beat. Reserve response queue capacity before accepting slave responses.
  function void drive_slave_interface_outputs();
    address_packet address_command;
    write_packet write_data_packet;
    int master_number;
    for (int slave_number=0; slave_number<NUMBER_OF_PORTS; slave_number++) begin
      // Every output has a default; no stale VALID or READY survives.
      slave_interfaces[slave_number].AWVALID=0;
      slave_interfaces[slave_number].AWID=0;
      slave_interfaces[slave_number].AWADDR=0;
      slave_interfaces[slave_number].AWLEN=0;
      slave_interfaces[slave_number].AWBURST=0;
      slave_interfaces[slave_number].AWLOCK=0;
      slave_interfaces[slave_number].AWCACHE=0;
      slave_interfaces[slave_number].AWPROT=0;
      slave_interfaces[slave_number].WVALID=0;
      slave_interfaces[slave_number].WDATA=0;
      slave_interfaces[slave_number].WSTRB=0;
      slave_interfaces[slave_number].WLAST=0;
      slave_interfaces[slave_number].BREADY=0;
      slave_interfaces[slave_number].ARVALID=0;
      slave_interfaces[slave_number].ARID=0;
      slave_interfaces[slave_number].ARADDR=0;
      slave_interfaces[slave_number].ARLEN=0;
      slave_interfaces[slave_number].ARBURST=0;
      slave_interfaces[slave_number].ARLOCK=0;
      slave_interfaces[slave_number].ARCACHE=0;
      slave_interfaces[slave_number].ARPROT=0;
      slave_interfaces[slave_number].RREADY=0;
      if (slave_interfaces[slave_number].ARESETn) begin
        case (slave_ports[slave_number].write_state)
          WRITE_ADDRESS: begin
            address_command = slave_ports[slave_number].write_command;
            slave_interfaces[slave_number].AWVALID=1;
            slave_interfaces[slave_number].AWID=address_command.transaction_id;
            slave_interfaces[slave_number].AWADDR=address_command.address;
            slave_interfaces[slave_number].AWLEN=address_command.burst_length;
            slave_interfaces[slave_number].AWBURST=address_command.burst_type;
            slave_interfaces[slave_number].AWLOCK=address_command.lock_attribute;
            slave_interfaces[slave_number].AWCACHE=address_command.cache_attribute;
            slave_interfaces[slave_number].AWPROT=address_command.protection_attribute;
          end
          WRITE_DATA: begin
            master_number=slave_ports[slave_number].write_owner;
            if (master_buffers[master_number].write_data.size()!=0) begin
              write_data_packet=master_buffers[master_number].write_data[0];
              slave_interfaces[slave_number].WVALID=1;
              slave_interfaces[slave_number].WDATA=write_data_packet.data;
              slave_interfaces[slave_number].WSTRB=write_data_packet.byte_strobe;
              slave_interfaces[slave_number].WLAST=write_data_packet.last_beat;
            end
          end
          WRITE_RESPONSE: begin
            master_number=slave_ports[slave_number].write_owner;
            // Reserve enough room for up to four slaves responding on the same edge.
            slave_interfaces[slave_number].BREADY = master_buffers[master_number].write_responses.size() <= RESPONSE_QUEUE_DEPTH-NUMBER_OF_PORTS;
          end
          default: ;
        endcase
        case (slave_ports[slave_number].read_state)
          READ_ADDRESS: begin
            address_command=slave_ports[slave_number].read_command;
            slave_interfaces[slave_number].ARVALID=1;
            slave_interfaces[slave_number].ARID=address_command.transaction_id;
            slave_interfaces[slave_number].ARADDR=address_command.address;
            slave_interfaces[slave_number].ARLEN=address_command.burst_length;
            slave_interfaces[slave_number].ARBURST=address_command.burst_type;
            slave_interfaces[slave_number].ARLOCK=address_command.lock_attribute;
            slave_interfaces[slave_number].ARCACHE=address_command.cache_attribute;
            slave_interfaces[slave_number].ARPROT=address_command.protection_attribute;
          end
          READ_DATA: begin
            master_number=slave_ports[slave_number].read_owner;
            slave_interfaces[slave_number].RREADY = master_buffers[master_number].read_responses.size() <= RESPONSE_QUEUE_DEPTH-NUMBER_OF_PORTS;
          end
          default: ;
        endcase
      end
    end
  endfunction

  // Sample all handshakes on rising edges and update outputs on falling edges to separate stimulus from sampling.
  task run_clocked_model();
    reset_state();
    drive_master_interface_outputs();
    drive_slave_interface_outputs();
    forever begin
      @(posedge master_interfaces[0].ACLK);
      if (!master_interfaces[0].ARESETn) reset_state();
      else begin
        complete_accepted_master_responses();
        process_slave_handshakes();
        buffer_master_requests();
        decode_and_arbitrate_addresses();
      end
      @(negedge master_interfaces[0].ACLK);
      drive_master_interface_outputs();
      drive_slave_interface_outputs();
    end
  endtask
endclass
