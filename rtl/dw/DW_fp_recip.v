// DW_fp_recip -- IEEE 754 floating-point reciprocal: z = 1 / a, rounded by rnd.
// Interface: Synopsys public template DW_fp_recip_inst.v (parameters
// sig_width, exp_width, ieee_compliance, faithful_round; ports a, rnd, z,
// status).
// Library-defined (see doc/families/fp.md): as DW_fp_div with a = 1.0
// (status[7] = divide by zero for a = +-0); faithful_round is accepted and
// ignored: the result is always correctly rounded.
module DW_fp_recip #(parameter sig_width = 23, parameter exp_width = 8,
                     parameter ieee_compliance = 0, parameter faithful_round = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  wire [sig_width+exp_width:0] one = {2'b00, {(exp_width-1){1'b1}}, {sig_width{1'b0}}};
  DW_fp_div #(.sig_width(sig_width), .exp_width(exp_width), .ieee_compliance(ieee_compliance))
    u_div (.a(one), .b(a), .rnd(rnd), .z(z), .status(status));
endmodule
