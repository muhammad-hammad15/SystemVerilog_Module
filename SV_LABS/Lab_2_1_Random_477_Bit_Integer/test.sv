`timescale 1ns/1ps

module test;
    typedef bit [476:0] uint477_t;
    uint477_t number;
    uint477_t reconstructed;
    bit [31:0] word_data;

    // Each call generates 32 random bits. The last chunk needs only 29 bits.
    function automatic uint477_t generate_random();
        uint477_t value;
        bit [31:0] last_word;
        for (int i = 0; i < 14; i++)
            value[i*32 +: 32] = $urandom();
        last_word = $urandom();
        value[476:448] = last_word[28:0];
        return value;
    endfunction

    initial begin
        number = generate_random();
        reconstructed = '0;

        // Print from the least significant word to the most significant word.
        for (int i = 0; i < 14; i++) begin
            word_data = number[i*32 +: 32];
            $display("Word %02d [bits %0d:%0d] = %08h",
                     i, i*32+31, i*32, word_data);
            reconstructed[i*32 +: 32] = word_data;
        end

        // Zero-pad the remaining 29 bits to make a 32-bit display word.
        word_data = {3'b000, number[476:448]};
        $display("Word 14 [bits 476:448, padded] = %08h", word_data);
        reconstructed[476:448] = word_data[28:0];
        if (reconstructed !== number || word_data[31:29] !== 3'b000)
            $fatal(1, "477-bit reconstruction failed");
        $display("PASS: Generated and printed all 477 bits");
        $finish;
    end
endmodule
