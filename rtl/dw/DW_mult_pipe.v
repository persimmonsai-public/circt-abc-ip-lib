// DW_mult_pipe -- stallable pipelined multiplier.
//   product = a * b, two's complement when tc = 1, valid num_stages - 1
//   enabled clock edges after the operands are applied.
//   stall_mode = 0: the pipeline advances every cycle; 1: it advances only
//     when en = 1 (en = 0 stalls every stage).
//   rst_mode = 0: no reset; 1: asynchronous; 2: synchronous (rst_n active
//     low, the pipeline is cleared to 0).
//   op_iso_mode is accepted and ignored (operand isolation is a power
//   optimisation; it does not change the function).
// Architecture: a combinational DW02_mult followed by num_stages - 1
// output registers. circt-abc does not retime by default, so the registers are not
// spread through the multiplier.
module DW_mult_pipe #(parameter a_width = 2, parameter b_width = 2,
                      parameter num_stages = 2, parameter stall_mode = 1,
                      parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input                        clk,
  input                        rst_n,
  input                        en,
  input                        tc,
  input  [a_width-1:0]         a,
  input  [b_width-1:0]         b,
  output [a_width+b_width-1:0] product
);
  wire [a_width+b_width-1:0] p;
  DW02_mult #(a_width, b_width) u_mult (.A(a), .B(b), .TC(tc), .PRODUCT(p));
  cip_pipe_reg #(a_width + b_width, num_stages - 1, stall_mode, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .en(en), .d(p), .q(product));
endmodule
