// The busy-ID arrays prevent a later transaction with the same master, direction and ID from overtaking an earlier response.
class id_tracker;
  // IDs are local to each master; read and write ID spaces are independent.
  local bit [15:0] busy_write_ids[NUMBER_OF_PORTS], busy_read_ids[NUMBER_OF_PORTS];
  // Clear all sixteen ID bits independently for each master and direction.
  function void reset_state();
    foreach (busy_write_ids[master_number]) begin
      busy_write_ids[master_number] = '0;
      busy_read_ids[master_number] = '0;
    end
  endfunction
  // An ID can be issued when its earlier write response has been accepted.
  function bit is_write_id_available(int master_number, transaction_id_type transaction_id);
    return !busy_write_ids[master_number][transaction_id];
  endfunction
  // An ID can be issued when its earlier final read beat has been accepted.
  function bit is_read_id_available(int master_number, transaction_id_type transaction_id);
    return !busy_read_ids[master_number][transaction_id];
  endfunction
  function void mark_write_id_busy(int master_number, transaction_id_type transaction_id);
    busy_write_ids[master_number][transaction_id] = 1;
  endfunction
  function void mark_read_id_busy(int master_number, transaction_id_type transaction_id);
    busy_read_ids[master_number][transaction_id] = 1;
  endfunction
  function void release_write_id(int master_number, transaction_id_type transaction_id);
    busy_write_ids[master_number][transaction_id] = 0;
  endfunction
  function void release_read_id(int master_number, transaction_id_type transaction_id);
    busy_read_ids[master_number][transaction_id] = 0;
  endfunction
endclass
