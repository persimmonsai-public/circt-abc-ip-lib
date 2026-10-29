// DW_fp_exp2 -- IEEE 754 base-2 exponential: z = 2^a.
// Interface: Synopsys public template DW_fp_exp2_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch; ports a, z, status).
// Accuracy contract (library-defined, see doc/families/fp.md): z is
// faithfully rounded -- one of the two floating-point neighbours of the
// exact 2^a, and exactly 2^a when that is representable (integer a).
// Rounding is to nearest of an internal approximation with error < 1/8 ulp.
// status: inexact = exact result not representable; huge = z is +inf from
// a finite a; tiny = z subnormal, or 0 from a nonzero result (possibly
// also when z = MinNorm); zero, infinity describe z; invalid = sNaN.
// 2^NaN = qNaN, 2^+inf = +inf, 2^-inf = +0 (exact). arch, ieee_compliance:
// accepted and ignored (full IEEE behaviour). sig_width <= 64.
module DW_fp_exp2 #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter ieee_compliance = 0, parameter arch = 0) (
  input  [sig_width+exp_width:0] a,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer N  = sig_width + 4;
  localparam integer Q  = sig_width + 8 + $clog2(N + 1);
  localparam integer MI = exp_width + $clog2(sig_width + 3);
  localparam integer XW = MI + Q + 1;
  localparam integer EW = MI + 4;

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [sig_width:0] ma;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  wire [MI+Q-1:0] X;
  wire lost, sat;
  cip_fp_fix #(.sig_width(sig_width), .exp_width(exp_width), .MI(MI), .QF(Q), .EW(EW))
    u_fx (.e(ea), .m(ma), .X(X), .lost(lost), .sat(sat));
  // x = -(X + lost fraction) for negative a: floor gives ~X when bits were lost
  wire [XW-1:0] xp = {1'b0, X};
  wire [XW-1:0] xs = ~sa ? xp : lost ? ~xp : (~xp + 1'b1);
  wire st = lost | (|xs[Q-1:0]);

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_exp2c #(.sig_width(sig_width), .exp_width(exp_width), .Q(Q), .XW(XW), .EW(EW)) u_e (
    .xs(xs), .st(st), .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire spec = na | ia;
  assign z = na ? qnan : ia ? (sa ? {W{1'b0}} : {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}}) : zr;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, qa,
                   (ia & ~sa) | (~spec & nf), (ia & sa) | (~spec & zf)};
endmodule
