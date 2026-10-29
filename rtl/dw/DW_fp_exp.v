// DW_fp_exp -- IEEE 754 natural exponential: z = e^a.
// Interface: Synopsys public template DW_fp_exp_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch; ports a, z, status).
// Accuracy contract (library-defined, see doc/families/fp.md): z is
// faithfully rounded -- one of the two floating-point neighbours of the
// exact e^a (e^0 = 1 exactly; every other e^a is irrational). status as
// for DW_fp_exp2 (inexact = a != 0). e^NaN = qNaN, e^+inf = +inf,
// e^-inf = +0. arch, ieee_compliance: accepted and ignored. sig_width <= 64.
// Architecture: t = |a| * log2(e) in fixed point (error < 2^-(Q+1)),
// then 2^t as in DW_fp_exp2 (cip_fp_exp2c).
module DW_fp_exp #(parameter sig_width = 23, parameter exp_width = 8,
                   parameter ieee_compliance = 0, parameter arch = 0) (
  input  [sig_width+exp_width:0] a,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer N  = sig_width + 4;
  localparam integer Q  = sig_width + 8 + $clog2(N + 1);
  localparam integer MI = exp_width + $clog2(sig_width + 3);
  localparam integer QE = Q + 2;                       // fraction bits of |a|
  localparam integer CB = QE + MI + 2;                 // bits of log2(e) (1 integer bit)
  localparam integer XW = MI + 1 + Q + 1;
  localparam integer EW = MI + 5;
  localparam [127:0] LOG2E = 128'h5c551d94ae0bf85ddf43ff68348e9f44;   // log2(e) * 2^126

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [sig_width:0] ma;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  wire [MI+QE-1:0] X;
  wire lost, sat;
  cip_fp_fix #(.sig_width(sig_width), .exp_width(exp_width), .MI(MI), .QF(QE), .EW(EW))
    u_fx (.e(ea), .m(ma), .X(X), .lost(lost), .sat(sat));
  wire [CB-1:0] c2 = LOG2E[127 -: CB];                // log2(e) * 2^(CB-2), truncated
  wire [MI+QE+CB-1:0] pr = X * c2;                     // |t| * 2^(QE+CB-2)
  // |t| with Q fraction bits (MI+1 integer bits), the rest truncated
  wire [MI+Q:0] T = sat ? {(MI+Q+1){1'b1}} : pr[CB+MI+Q -: MI+Q+1];
  wire [XW-1:0] tp = {1'b0, T};
  wire nz = ~za;
  wire [XW-1:0] xs = ~sa ? tp : nz ? ~tp : tp;        // negative: floor of -(T + fraction)
  wire st = nz;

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
