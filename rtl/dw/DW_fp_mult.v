// DW_fp_mult -- IEEE 754 floating-point multiplier: z = a * b, rounded by rnd.
// Interface: Synopsys public template DW_fp_mult_inst.v (parameters
// sig_width, exp_width, ieee_compliance, en_ubr_flag; ports a, b, rnd, z,
// status).
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout, canonical NaN output, tininess after rounding, ieee_compliance = 0
// behaving like 1, and en_ubr_flag accepted and ignored.
// Architecture: normalize subnormal operands, full P x P product,
// one-bit normalize, round (cip_fp_rnd).
module DW_fp_mult #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter ieee_compliance = 0, parameter en_ubr_flag = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire sa, sb, za, zb, ia, ib, na, nb, qa, qb;
  wire [exp_width-1:0] ea, eb;
  wire [P-1:0] ma, mb, mna, mnb;
  wire [EW-1:0] ena, enb;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mna), .en(ena));
  cip_fp_norm #(sig_width, exp_width, EW) u_nb (.e(eb), .m(mb), .mn(mnb), .en(enb));

  wire [2*P-1:0] prod = mna * mnb;
  wire           top  = prod[2*P-1];
  wire [2*P-1:0] pn   = top ? prod : {prod[2*P-2:0], 1'b0};
  wire [EW-1:0]  E    = ena + enb - BIAS + {{(EW-1){1'b0}}, top};
  wire s = sa ^ sb;

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(2*P), .EW(EW)) u_rnd (
    .s(s), .E(E), .M(pn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire nan_o = na | nb | (ia & zb) | (za & ib);
  wire inv   = qa | qb | (ia & zb) | (za & ib);
  wire inf_o = ~nan_o & (ia | ib);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan : inf_o ? {s, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & nf), ~spec & zf};
endmodule
