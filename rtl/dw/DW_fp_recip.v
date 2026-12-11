// DW_fp_recip -- IEEE 754 floating-point reciprocal: z = 1 / a, rounded by rnd.
// Interface: Synopsys public template DW_fp_recip_inst.v (parameters
// sig_width, exp_width, ieee_compliance, faithful_round; ports a, rnd, z,
// status).
// Library-defined (see doc/families/fp.md): as DW_fp_div with a = 1.0
// (status[7] = divide by zero for a = +-0); faithful_round is accepted and
// ignored: the result is always correctly rounded.
// Architecture: DW_fp_div's (SRT significand division, cip_fp_divq, and the
// shared rounder) with the dividend fixed at 1.0. A subnormal a is normalized
// by at most three positions: with three or more leading zeros in its
// significand, 1 / a >= 2^(bias+1) overflows whatever the significand, so the
// exponent with the shift clamped at 3 already rounds to the overflow result.
// 1 / a > 2^-(bias+1), so a subnormal result needs a shift of at most two
// positions in the rounder (DSHMAX).
module DW_fp_recip #(parameter sig_width = 23, parameter exp_width = 8,
                     parameter ieee_compliance = 0, parameter faithful_round = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer K  = P + 1;                     // q has P+1 or P+2 bits: P kept, a guard bit, the rest sticky
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire sb, zb, ib, nb, qb;
  wire [exp_width-1:0] eb;
  wire [P-1:0] mb;
  cip_fp_dec #(sig_width, exp_width) u_db (.a(a), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));

  // leading zeros of mb clamped at 3, and the shifted significand
  wire [1:0] lz = mb[P-1] ? 2'd0 : mb[P-2] ? 2'd1 : (P > 2 && mb[P-3]) ? 2'd2 : 2'd3;
  wire [P+2:0] msh = {mb, 3'b000} << lz;
  // b == 0 or a clamped shift leaves the divisor without its MSB: forced (the
  // result is a special case or an overflow then)
  wire [P-1:0] mnb = {1'b1, msh[P+1:3]};
  wire [EW-1:0] enb = {{(EW-exp_width){1'b0}}, eb} - {{(EW-2){1'b0}}, lz};

  wire [K:0] q;
  wire       qst;
  // overlapped digit selection on every third row (OV = 3): smaller and, after sizing, no slower than on every
  // row in the unit bench (2026-12-10: 811 against 900 um^2, reg->reg -0.172 against -0.213 ns)
  cip_fp_divq #(.P(P), .K(K), .OV(3)) u_q (.x({1'b1, {(P-1){1'b0}}}), .y(mnb), .q(q), .st(qst));
  wire         top = q[K];
  wire [K:0]   qn  = top ? q : {q[K-1:0], 1'b0};
  wire [EW-1:0] E  = BIAS - enb + BIAS - {{(EW-1){1'b0}}, ~top};
  wire s = sb;

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  // 1 / a > 2^-(bias+1) for every finite a, so E >= -1: a subnormal result is shifted by at most 2
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(K+1), .EW(EW), .DSHMAX(2)) u_rnd (
    .s(s), .E(E), .M(qn), .st(qst), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire nan_o = nb;
  wire inv   = qb;
  wire dz    = ~nan_o & zb;
  wire inf_o = ~nan_o & zb;
  wire zer_o = ~nan_o & ib;
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan
           : inf_o ? {s, {exp_width{1'b1}}, {sig_width{1'b0}}}
           : zer_o ? {s, {(W-1){1'b0}}}
           : zr;
  wire spec = nan_o | inf_o | zer_o;
  assign status = {dz, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                   inf_o | (~spec & nf), zer_o | (~spec & zf)};
endmodule
