// DW_fp_addsub -- IEEE 754 floating-point adder/subtractor:
//   op = 0: z = a + b;  op = 1: z = a - b (library-defined encoding, as for
//   DW01_addsub), rounded by rnd.
// Interface: Synopsys public template DW_fp_addsub_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, b, rnd, op, z, status).
// Library-defined (see doc/families/fp.md): op and rnd encodings,
// status[7:0] layout, canonical NaN output, tininess after rounding, and
// ieee_compliance = 0 behaving like 1.
module DW_fp_addsub #(parameter sig_width = 23, parameter exp_width = 8,
                      parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  input                          op,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  cip_fp_add #(.sig_width(sig_width), .exp_width(exp_width)) u_add (
    .a(a), .b(b), .rnd(rnd), .sub(op), .z(z), .status(status));
endmodule
