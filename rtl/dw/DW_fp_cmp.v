// DW_fp_cmp -- IEEE 754 floating-point comparator with min/max outputs.
//   aeqb/altb/agtb: a == b, a < b, a > b (+0 == -0); all 0 and unordered = 1
//   when either input is a NaN.
//   zctr = 0: z0 = min(a, b), z1 = max(a, b); zctr = 1: z0 = max, z1 = min
//   (as listed for CW_fp_cmp).
// Interface: Synopsys public template DW_fp_cmp_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, b, zctr, aeqb, altb,
// agtb, unordered, z0, z1, status0, status1).
// Library-defined (see doc/families/fp.md): when the inputs are equal or
// unordered the operands pass straight through (z0 = a, z1 = b, NaNs
// unchanged); status0/status1 describe z0/z1: bit 0 zero, bit 1 infinity,
// bit 2 invalid (either input a signaling NaN), bit 7 = "this output is
// operand a"; other bits 0. ieee_compliance = 0 behaves like 1.
module DW_fp_cmp #(parameter sig_width = 23, parameter exp_width = 8,
                   parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input                          zctr,
  output                         aeqb,
  output                         altb,
  output                         agtb,
  output                         unordered,
  output [sig_width+exp_width:0] z0,
  output [sig_width+exp_width:0] z1,
  output [7:0]                   status0,
  output [7:0]                   status1
);
  localparam integer W = sig_width + exp_width + 1;
  wire sa, sb, za, zb, ia, ib, na, nb, qa, qb;
  wire [exp_width-1:0] ea, eb;
  wire [sig_width:0] ma, mb;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));

  wire un  = na | nb;
  wire bz  = za & zb;
  wire mlt = a[W-2:0] < b[W-2:0];
  wire mgt = a[W-2:0] > b[W-2:0];
  wire lt0 = (sa != sb) ? sa : (sa ? mgt : mlt);
  wire gt0 = (sa != sb) ? sb : (sa ? mlt : mgt);
  assign unordered = un;
  assign aeqb = ~un & (bz | (a == b));
  assign altb = ~un & ~bz & lt0;
  assign agtb = ~un & ~bz & gt0;

  wire swap = zctr ? altb : agtb;
  assign z0 = swap ? b : a;
  assign z1 = swap ? a : b;
  wire inv = qa | qb;
  wire z0z = swap ? zb : za, z0i = swap ? ib : ia;
  wire z1z = swap ? za : zb, z1i = swap ? ia : ib;
  assign status0 = {~swap, 4'b0000, inv, z0i, z0z};
  assign status1 = {swap, 4'b0000, inv, z1i, z1z};
endmodule
