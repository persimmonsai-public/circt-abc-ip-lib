// cip_fp_log -- IEEE 754 logarithm, faithfully rounded (internal helper of
// DW_fp_log2 (KIND 0) and DW_fp_ln (KIND 1); doc/families/fp.md).
//   a = u * 2^E', u in [1, 2) (subnormals normalized), so
//   log(a) = E' * L + log(u), L = 1 (log2) or ln 2 (ln).
//   log(u) is computed in fixed point with Q fraction bits:
//     N0 = P + 7 steps of multiplicative normalization (x <- x * (1 + 2^-i)
//     while that stays below 2, adding K(i) = log(1 + 2^-i)), then the
//     residual d = (2 - x)/2 < 2^-N0 is taken to first order:
//     log(u) = L - sum K(i) - k*d, k = log2(e) (log2) or 1 (ln); the
//     dropped d^2 term is below 2^-2N0.
//   Q = 2P + 5 + clog2(N0+1) keeps the absolute error below 2^-(2P+2),
//   which is below 1/4 ulp of the smallest nonzero result (|log a| near
//   2^-(P), at a = 1 +- 1 ulp); larger results only gain margin.
//   E' * L + log(u) is formed exactly in fixed point (sign from E'),
//   a sticky 1 is appended unless the result is exact, and cip_fp_fxr
//   rounds once to nearest-even. Exact: log2 of a power of two (an
//   integer), ln(1) = 0.
//   Specials: log(+-0) = -inf with divide-by-zero (status[7]); log(+inf) =
//   +inf; NaN, a < 0 (including -inf) -> canonical qNaN, invalid for an
//   sNaN or a < 0.
//   Limit: sig_width <= 56 (64-entry constant table, Q <= 126).
module cip_fp_log #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter KIND = 0) (
  input  [sig_width+exp_width:0] a,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W    = sig_width + exp_width + 1;
  localparam integer P    = sig_width + 1;
  localparam integer N0   = P + 7;
  localparam integer Q    = 2 * P + 5 + $clog2(N0 + 1);
  localparam integer BIAS = (1 << (exp_width - 1)) - 1;
  localparam integer EB   = exp_width + $clog2(sig_width + 3) + 1;  // |E'| bits
  localparam integer EW   = EB + 2;                                 // signed exponent
  localparam integer DW   = Q - N0 + 2;                             // residual bits
  localparam integer MB   = EB + 3 + Q;                             // |result| bits
  localparam integer AW   = MB + 1;                                 // + sticky

  // ---- decode and normalize
  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [sig_width:0]   ma, mn;
  wire [EW-1:0]        en;
  cip_fp_dec #(sig_width, exp_width) u_d (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(.sig_width(sig_width), .exp_width(exp_width), .EW(EW)) u_n (.e(ea), .m(ma), .mn(mn), .en(en));
  localparam [EW-1:0] BIASW = BIAS;
  wire [EW-1:0] ep   = en - BIASW;                 // E', two's complement
  wire          eneg = ep[EW-1];
  wire [EW-1:0] eabs = eneg ? (~ep + 1'b1) : ep;
  wire          f0   = ~|mn[sig_width-1:0];        // u == 1

  // ---- constants
  wire [N0*Q-1:0] c;
  wire [Q-1:0]    ln2q, l2eh;
  cip_fx_ctab #(.KIND(KIND), .N(N0), .Q(Q)) u_tab (.c(c), .k(ln2q));
  cip_fx_l2e  #(.Q(Q)) u_l2e (.h(l2eh));

  // ---- log(u): multiplicative normalization toward 2
  wire [Q:0]   x   [0:N0];                         // 1 integer bit
  wire [Q+1:0] acc [0:N0];
  assign x[0]   = {mn, {(Q-sig_width){1'b0}}};
  assign acc[0] = {(Q+2){1'b0}};
  genvar i;
  generate
    for (i = 1; i <= N0; i = i + 1) begin : g_st
      wire [Q+1:0] t  = {1'b0, x[i-1]} + {1'b0, (x[i-1] >> i)};
      wire         ok = ~t[Q+1];
      assign x[i]   = ok ? t[Q:0] : x[i-1];
      assign acc[i] = ok ? (acc[i-1] + {2'b00, c[(i-1)*Q +: Q]}) : acc[i-1];
    end
  endgenerate
  wire [Q+1:0] two  = {2'b10, {Q{1'b0}}};
  wire [Q+1:0] diff = two - {1'b0, x[N0]};         // 2 - x, below 2^-(N0-1)
  wire [DW-1:0] d   = diff[DW:1];                  // (2 - x) / 2
  wire [Q+1:0] corr;
  generate
    if (KIND == 0) begin : g_c2                     // d * log2(e) = d * 2h / 2^Q
      wire [DW+Q-1:0] pr = d * l2eh;
      assign corr = pr[DW+Q-1:Q-1];
    end else begin : g_ce
      assign corr = {{(Q+2-DW){1'b0}}, d};
    end
  endgenerate
  wire [Q+1:0] L    = (KIND == 0) ? {2'b01, {Q{1'b0}}} : {2'b00, ln2q};
  wire [Q+1:0] lgv  = L - acc[N0] - corr;
  wire [Q+1:0] lgu  = (f0 | lgv[Q+1]) ? {(Q+2){1'b0}} : lgv;   // >= 0; exactly 0 for u = 1

  // ---- |E'| * L +- log(u)
  wire [MB-1:0] el;
  generate
    if (KIND == 0) begin : g_el2
      assign el = {{(MB-EW-Q){1'b0}}, eabs, {Q{1'b0}}};
    end else begin : g_ele
      wire [EW+Q-1:0] pr = eabs * ln2q;
      assign el = {{(MB-EW-Q){1'b0}}, pr};
    end
  endgenerate
  wire [MB-1:0] lw  = {{(MB-Q-2){1'b0}}, lgu};
  wire [MB-1:0] mag = eneg ? (el - lw) : (el + lw);
  wire exact = f0 & ((KIND == 0) | ~|ep);

  localparam integer ESH = AW + BIAS - Q - 2;
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_fxr #(.sig_width(sig_width), .exp_width(exp_width), .AW(AW), .ESH(ESH)) u_r (
    .s(eneg), .R({mag, ~exact}), .rnd(3'b000),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  // ---- specials
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire [W-1:0] pinf = {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}};
  wire [W-1:0] ninf = {1'b1, {exp_width{1'b1}}, {sig_width{1'b0}}};
  wire bad  = sa & ~za & ~na;                      // a < 0 (including -inf)
  wire spec = na | za | ia | bad;
  assign z = (na | bad) ? qnan : za ? ninf : ia ? pinf : zr;
  assign status = {za, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, qa | bad,
                   za | (ia & ~sa) | (~spec & nf), ~spec & zf};
endmodule
