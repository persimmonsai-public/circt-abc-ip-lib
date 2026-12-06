// DW_sqrt_pipe -- stallable pipelined integer square root.
//   root = floor(sqrt(a)) (DW_sqrt; tc_mode = 1 takes the root of |a|),
//   valid num_stages - 1 enabled clock edges after a is applied.
//   stall_mode, rst_mode, op_iso_mode: as DW_mult_pipe.
// Architecture: combinational DW_sqrt, then num_stages - 1 output
// registers (circt-abc does not retime by default).
module DW_sqrt_pipe #(parameter width = 2, parameter tc_mode = 0,
                      parameter num_stages = 2, parameter stall_mode = 1,
                      parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input                    clk,
  input                    rst_n,
  input                    en,
  input  [width-1:0]       a,
  output [(width+1)/2-1:0] root
);
  wire [(width+1)/2-1:0] r;
  DW_sqrt #(width, tc_mode) u_sqrt (.a(a), .root(r));
  cip_pipe_reg #((width + 1) / 2, num_stages - 1, stall_mode, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .en(en), .d(r), .q(root));
endmodule
