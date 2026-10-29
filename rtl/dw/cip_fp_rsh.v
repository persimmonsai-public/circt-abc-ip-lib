// cip_fp_rsh -- logical right shift that also reports whether any 1 was
// shifted out (sticky). Internal helper of the DW_fp_* family.
//   sh >= W gives y = 0, st = |a.
module cip_fp_rsh #(parameter W = 8, parameter SW = 4) (
  input  [W-1:0]  a,
  input  [SW-1:0] sh,
  output [W-1:0]  y,
  output          st
);
  wire big = (sh >= W);
  wire [2*W-1:0] t = {a, {W{1'b0}}} >> (big ? 0 : sh);
  assign y  = big ? {W{1'b0}} : t[2*W-1:W];
  assign st = big ? (|a) : (|t[W-1:0]);
endmodule
