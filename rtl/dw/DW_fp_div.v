// DW_fp_div -- IEEE 754 floating-point divider: z = a / b, rounded by rnd.
// Interface: Synopsys public template DW_fp_div_inst.v (parameters
// sig_width, exp_width, ieee_compliance, faithful_round, en_ubr_flag;
// ports a, b, rnd, z, status).
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout (status[7] = divide by zero: finite nonzero a / 0), canonical NaN
// output, tininess after rounding, ieee_compliance = 0 behaving like 1.
// faithful_round and en_ubr_flag are accepted and ignored: the result is
// always correctly rounded (which is also faithful).
// Architecture: normalize subnormal operands, SRT significand
// division with a remainder sticky bit (cip_fp_divq), round (cip_fp_rnd).
module DW_fp_div #(parameter sig_width = 23, parameter exp_width = 8,
                   parameter ieee_compliance = 0, parameter faithful_round = 0,
                   parameter en_ubr_flag = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer K  = P + 1;                     // q has P+1 or P+2 bits: P kept, a guard bit, the rest sticky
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

  // b == 0 would leave the divisor without its MSB; it is a special case below
  wire [K:0] q;
  wire       qst;
  cip_fp_divq #(.P(P), .K(K)) u_q (.x(mna), .y(zb ? {1'b1, {(P-1){1'b0}}} : mnb), .q(q), .st(qst));
  wire         top = q[K];
  wire [K:0]   qn  = top ? q : {q[K-1:0], 1'b0};
  wire [EW-1:0] E  = ena - enb + BIAS - {{(EW-1){1'b0}}, ~top};
  wire s = sa ^ sb;

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(K+1), .EW(EW)) u_rnd (
    .s(s), .E(E), .M(qn), .st(qst), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire nan_o = na | nb | (za & zb) | (ia & ib);
  wire inv   = qa | qb | (za & zb) | (ia & ib);
  wire dz    = ~nan_o & zb & ~za & ~ia;
  wire inf_o = ~nan_o & (ia | zb);
  wire zer_o = ~nan_o & (za | ib);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan
           : inf_o ? {s, {exp_width{1'b1}}, {sig_width{1'b0}}}
           : zer_o ? {s, {(W-1){1'b0}}}
           : zr;
  wire spec = nan_o | inf_o | zer_o;
  assign status = {dz, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                   inf_o | (~spec & nf), zer_o | (~spec & zf)};
endmodule
