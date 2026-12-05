`timescale 1ns/1ps

module test;
    string sarr[256];
    localparam int MIN_LEN = 5;
    localparam int MAX_LEN = 15;

    // Generate a string of randomly selected letters and digits.
    function automatic string random_string();
        string alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
        string result = "";
        int length;
        int index;
        length = $urandom_range(MAX_LEN, MIN_LEN);
        for (int i = 0; i < length; i++) begin
            index = $urandom_range(alphabet.len()-1, 0);
            result = {result, alphabet.substr(index, index)};
        end
        return result;
    endfunction

    initial begin
        // Initialize every entry of the fixed-size string array.
        foreach (sarr[i]) begin
            sarr[i] = random_string();
            if (sarr[i].len() < MIN_LEN || sarr[i].len() > MAX_LEN)
                $fatal(1, "Invalid string length at index %0d", i);
            $display("sarr[%0d] = %s", i, sarr[i]);
        end
        $display("PASS: Initialized all %0d strings", $size(sarr));
        $finish;
    end
endmodule
