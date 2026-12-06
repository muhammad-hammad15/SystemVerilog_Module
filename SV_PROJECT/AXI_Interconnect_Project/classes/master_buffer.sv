// Each master has independent queues for the five AXI channels. Queue entries are removed only when consumed.
class master_buffer;
  // Separate queues preserve independent AW, W, AR, B and R channels.
  address_packet write_addresses[$];
  write_packet write_data[$];
  address_packet read_addresses[$];
  write_response write_responses[$];
  read_response read_responses[$];
  // W has no ID in the assignment; only one active W destination per master.
  int write_destination;
  // Empty all queues and set the write destination to -1, meaning no active write stream.
  function void reset_state();
    write_addresses.delete();
    write_data.delete();
    read_addresses.delete();
    write_responses.delete();
    read_responses.delete();
    write_destination = -1;
  endfunction
endclass
