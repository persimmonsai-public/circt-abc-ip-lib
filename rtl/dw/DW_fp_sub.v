// DW_fp_sub -- IEEE 754 floating-point subtractor: z = a - b, rounded by rnd.
// Interface: Synopsys public template DW_fp_sub_inst.v (parameters sig_width,
// exp_width, ieee_compliance; ports a, b, rnd, z, status).
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout, canonical NaN output, tininess after rounding, and
// ieee_compliance = 0 behaving like 1 (full IEEE: subnormals and NaNs).
module DW_fp_sub #(parameter sig_width = 23, parameter exp_width = 8,
                  parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  cip_fp_add #(.sig_width(sig_width), .exp_width(exp_width)) u_add (
    .a(a), .b(b), .rnd(rnd), .sub(1'b1), .z(z), .status(status));
endmodule
