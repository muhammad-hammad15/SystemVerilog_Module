// Shared constants and packet types are used by the interconnect and testbench. Packet fields group existing interface signals.
`timescale 1ns/1ps
package axi_types_pkg;
  parameter int NUMBER_OF_PORTS = 4;
  parameter int ADDRESS_QUEUE_DEPTH = 4;
  parameter int WRITE_DATA_QUEUE_DEPTH = 16;
  parameter int RESPONSE_QUEUE_DEPTH = 16;
  typedef logic [31:0] word_type;
  typedef logic [3:0] transaction_id_type;
  localparam logic [1:0] FIXED = 2'b00, INCR = 2'b01, WRAP = 2'b10;
  localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

  typedef enum {WRITE_IDLE, WRITE_ADDRESS, WRITE_DATA, WRITE_RESPONSE} write_state_type;
  typedef enum {READ_IDLE, READ_ADDRESS, READ_DATA} read_state_type;

  // Address packets hold the fields common to AW and AR.
  typedef struct packed {
    transaction_id_type transaction_id;
    word_type address;
    logic [3:0] burst_length;
    logic [1:0] burst_type;
    logic [1:0] lock_attribute;
    logic [3:0] cache_attribute;
    logic [2:0] protection_attribute;
  } address_packet;
  typedef struct packed {
    word_type data;
    logic [3:0] byte_strobe;
    logic last_beat;
  } write_packet;
  typedef struct packed {
    transaction_id_type transaction_id;
    logic [1:0] response;
  } write_response;
  typedef struct packed {
    transaction_id_type transaction_id;
    word_type data;
    logic last_beat;
  } read_response;

  // Each transfer contains four bytes; the interface has no beat-size field.
  // The encoded length is one less than the beat count. WRAP returns to the aligned boundary when the span ends.
  function automatic word_type calculate_next_burst_address(word_type current_address, address_packet command);
    word_type burst_span_bytes, wrap_boundary_address, incremented_address;
    burst_span_bytes = (int'(command.burst_length) + 1) * 4;
    wrap_boundary_address = (current_address / burst_span_bytes) * burst_span_bytes;
    incremented_address = current_address + 4;
    case (command.burst_type)
      FIXED: return current_address;
      WRAP:  return (incremented_address == wrap_boundary_address + burst_span_bytes) ? wrap_boundary_address : incremented_address;
      default: return incremented_address;
    endcase
  endfunction
endpackage
