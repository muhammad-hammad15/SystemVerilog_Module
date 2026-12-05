`timescale 1ns/1ps

module counter (
    input logic clock,
    input logic [2:0] mode,
    input logic load,
    input logic [31:0] din,
    input logic up_down,
    input logic [31:0] sat_count,
    input logic enable,
    input logic reset,
    output logic timer_event,
    output logic [31:0] count
);
    logic [31:0] step_size;
    logic [32:0] next_up;

    // Mode 0 gives a step of 1, and mode 7 gives a step of 8.
    assign step_size = {29'b0, mode} + 32'd1;
    // Use an extra bit to avoid losing the carry near the 32-bit limit.
    assign next_up = {1'b0, count} + {1'b0, step_size};

    always_ff @(posedge clock) begin
        if (reset) begin
            count <= 0;
            timer_event <= 0;
        end else begin
            // The event is asserted on enabled cycles at the terminal value.
            timer_event <= 0;
            if (load && !enable)
                count <= din;
            else if (enable) begin
                if (up_down) begin
                    // Clamp at the saturation value even if a step crosses it.
                    if (next_up >= {1'b0, sat_count}) begin
                        count <= sat_count;
                        timer_event <= 1;
                    end else
                        count <= next_up[31:0];
                end else begin
                    // Prevent unsigned underflow while counting down.
                    if (count <= step_size) begin
                        count <= 0;
                        timer_event <= 1;
                    end else
                        count <= count - step_size;
                end
            end
        end
    end
endmodule
