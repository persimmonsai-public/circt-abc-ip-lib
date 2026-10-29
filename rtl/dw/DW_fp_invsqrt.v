// DW_fp_invsqrt -- IEEE 754 reciprocal square root: z = 1 / sqrt(a),
// correctly rounded by rnd.
// Interface: Synopsys public template DW_fp_invsqrt_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, rnd, z, status).
// Special values follow IEEE 754-2019 rSqrt: 1/sqrt(+-0) = +inf with
// status[7] (divide by zero), 1/sqrt(+inf) = +0, any other negative a
// (including -inf) gives the canonical quiet NaN with invalid.
// Library-defined (see doc/families/fp.md): correct rounding in every rnd
// mode, rnd encoding, status[7:0] layout, canonical NaN output,
// ieee_compliance = 0 behaving like 1.
// Architecture: normalize a = m * 2^k (m in [1, 2)). T = floor(2^(2P+3)/m)
// by restoring division (cip_fp_divq), halved when k is even; then
// root = isqrt(T) (cip_fp_isqrt), so root = floor(2^(P+1) * sqrt(2^j/m))
// with j = 1 (k odd) or 0 (k even). floor(sqrt(floor(X))) = floor(sqrt(X)),
// and sqrt(X) is an integer only if X is an integer perfect square, so the
// division and root remainders together are an exact sticky bit (the bit
// dropped by the halving can be 1 only when the division is already
// inexact: 2^K/m is an integer only for m = 1, where T = 2^K). root has
// P+1 or P+2 bits, so no rounding boundary lies strictly between root and
// root + 1.
module DW_fp_invsqrt #(parameter sig_width = 23, parameter exp_width = 8,
                       parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer N  = P + 1;                     // root bits below 1.0
  localparam integer K  = 2 * N + 1;                 // quotient bits below 1.0
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [P-1:0] ma, mn;
  wire [EW-1:0] en;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mn), .en(en));

  // T = floor(2^K / m), m = mn / 2^(P-1); a = 0 would leave the divisor
  // without its MSB (a special case below)
  wire [K:0] T;
  wire       qst;
  cip_fp_divq #(.P(P), .K(K)) u_q (.x({1'b1, {(P-1){1'b0}}}),
                                   .y(za ? {1'b1, {(P-1){1'b0}}} : mn), .q(T), .st(qst));
  wire [EW-1:0] k   = en - BIAS;                     // unbiased exponent of a
  wire          odd = k[0];
  wire [K:0]    rad = odd ? T : {1'b0, T[K:1]};
  wire [N:0]    root;
  wire          rst;
  cip_fp_isqrt #(.W(K + 1)) u_sq (.x(rad), .root(root), .st(rst));
  wire st = qst | rst;

  // value = root / 2^N * 2^(-e2), e2 = (k + odd) / 2
  wire [EW-1:0] ko  = k + {{(EW-1){1'b0}}, odd};
  wire [EW-1:0] e2  = {ko[EW-1], ko[EW-1:1]};
  wire          top = root[N];
  wire [N:0]    M   = top ? root : {root[N-1:0], 1'b0};
  wire [EW-1:0] E   = BIAS - e2 - {{(EW-1){1'b0}}, ~top};

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(N+1), .EW(EW)) u_rnd (
    .s(1'b0), .E(E), .M(M), .st(st), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire neg   = sa & ~za & ~na;
  wire nan_o = na | neg;
  wire inv   = qa | neg;
  wire dz    = ~nan_o & za;                          // +-0 -> +inf
  wire zer_o = ~nan_o & ia;                          // +inf -> +0
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan
           : dz    ? {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}}
           : zer_o ? {W{1'b0}}
           : zr;
  wire spec = nan_o | dz | zer_o;
  assign status = {dz, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                   dz | (~spec & nf), zer_o | (~spec & zf)};
endmodule
