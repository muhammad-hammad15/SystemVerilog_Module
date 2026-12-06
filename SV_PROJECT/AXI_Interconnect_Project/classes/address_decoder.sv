// The upper two address bits select one of the four slave address regions.
class address_decoder;
  // Bits 31:30 encode slave numbers 0, 1, 2 and 3.
  function int select_slave_from_address(word_type address);
    return int'(address[31:30]);
  endfunction
endclass
