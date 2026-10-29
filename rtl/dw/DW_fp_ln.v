// DW_fp_ln -- IEEE 754 natural logarithm: z = ln(a).
// Interface: Synopsys public template DW_fp_ln_inst.v (parameters
// sig_width, exp_width, ieee_compliance, extra_prec, arch; ports a, z,
// status). Accuracy contract (library-defined, see doc/families/fp.md):
// z is faithfully rounded -- one of the two floating-point neighbours of
// the exact result, and exactly it when representable (a = 1). Behaviour, status and specials: cip_fp_log.v.
// ieee_compliance, extra_prec and arch are accepted and ignored (full IEEE
// behaviour, always the most accurate result). sig_width <= 56.
module DW_fp_ln #(parameter sig_width = 10, parameter exp_width = 5,
                 parameter ieee_compliance = 0, parameter extra_prec = 0,
                 parameter arch = 0) (
  input  [sig_width+exp_width:0] a,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  cip_fp_log #(.sig_width(sig_width), .exp_width(exp_width), .KIND(1)) u_log (
    .a(a), .z(z), .status(status));
endmodule
