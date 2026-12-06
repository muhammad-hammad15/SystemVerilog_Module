// Each slave uses independent read and write arbiters. The priority rotates after a request is reserved.
class round_robin_arbiter;
  local int next_priority_master;
  function new();
    reset_state();
  endfunction
  function void reset_state();
    next_priority_master = 0;
  endfunction
  // Choosing does not change priority. Advance only when a request is reserved.
  // Check each master once, starting from the current priority. Return -1 if no request is eligible.
  function int select_requesting_master(bit [NUMBER_OF_PORTS-1:0] requesting_masters);
    int candidate_master;
    for (int offset=0; offset<NUMBER_OF_PORTS; offset++) begin
      candidate_master = (next_priority_master + offset) % NUMBER_OF_PORTS;
      if (requesting_masters[candidate_master]) return candidate_master;
    end
    return -1;
  endfunction
  // Move priority to the master following the selected master, wrapping from 3 to 0.
  function void advance_arbitration_priority(int master_number);
    next_priority_master = (master_number + 1) % NUMBER_OF_PORTS;
  endfunction
endclass
