// Each slave port stores the selected commands, source master numbers and remaining beat counts for its read and write paths.
class slave_port_state;
  write_state_type write_state;
  read_state_type read_state;
  address_packet write_command, read_command;
  int write_owner, read_owner;
  int remaining_write_beats, remaining_read_beats;
  round_robin_arbiter write_arbiter, read_arbiter;
  // Create the two independent arbiter objects for this slave.
  function new();
    write_arbiter = new();
    read_arbiter = new();
    reset_state();
  endfunction
  // Return both state machines to IDLE and release their saved master owners.
  function void reset_state();
    write_state = WRITE_IDLE;
    read_state = READ_IDLE;
    write_command = '0;
    read_command = '0;
    write_owner = -1;
    read_owner = -1;
    remaining_write_beats = 0;
    remaining_read_beats = 0;
    write_arbiter.reset_state();
    read_arbiter.reset_state();
  endfunction
endclass
