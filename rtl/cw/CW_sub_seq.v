// CW_sub_seq -- sequential (multi-cycle) subtractor, ChipWare interface (no
// DesignWare equivalent). diff = a - b, unsigned, modulo 2^a_width
// (b zero-extended or truncated to a_width bits).
// Handshake as DW_mult_seq (start/hold/complete, input_mode, output_mode,
// early_start; rst_mode 0 = asynchronous, 1 = synchronous). Implementation:
// cip_addsub_seq, num_cyc - 1 chunks least significant first.
module CW_sub_seq #(parameter a_width = 3, parameter b_width = 3, parameter num_cyc = 3,
                    parameter rst_mode = 0, parameter input_mode = 1,
                    parameter output_mode = 1, parameter early_start = 0) (
  input                clk,
  input                rst_n,
  input                hold,
  input                start,
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output               complete,
  output [a_width-1:0] diff
);
  cip_addsub_seq #(a_width, b_width, num_cyc, rst_mode, input_mode, output_mode,
                   early_start, 1) u_seq (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b),
    .complete(complete), .res(diff));
endmodule
