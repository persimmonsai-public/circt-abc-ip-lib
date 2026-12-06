// DW_div_pipe -- stallable pipelined divider.
//   quotient/remainder/divide_by_0 are DW_div's (tc_mode, rem_mode and the
//   divide-by-zero outputs as documented there), valid num_stages - 1
//   enabled clock edges after the operands are applied.
//   stall_mode, rst_mode, op_iso_mode: as DW_mult_pipe (0/1/2 = no reset,
//   asynchronous, synchronous; op_iso_mode ignored).
// Architecture: combinational DW_div, then num_stages - 1 output registers
// (circt-abc does not retime by default).
module DW_div_pipe #(parameter a_width = 8, parameter b_width = 8,
                     parameter tc_mode = 0, parameter rem_mode = 1,
                     parameter num_stages = 2, parameter stall_mode = 1,
                     parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input                clk,
  input                rst_n,
  input                en,
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output [a_width-1:0] quotient,
  output [b_width-1:0] remainder,
  output               divide_by_0
);
  wire [a_width-1:0] q;
  wire [b_width-1:0] r;
  wire               z;
  DW_div #(a_width, b_width, tc_mode, rem_mode) u_div (
    .a(a), .b(b), .quotient(q), .remainder(r), .divide_by_0(z));
  cip_pipe_reg #(a_width + b_width + 1, num_stages - 1, stall_mode, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .en(en), .d({q, r, z}),
    .q({quotient, remainder, divide_by_0}));
endmodule
