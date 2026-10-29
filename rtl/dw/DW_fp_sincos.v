// DW_fp_sincos -- IEEE 754 sine / cosine.
// Interface: Synopsys public template DW_fp_sincos_inst.v (parameters
// sig_width, exp_width, ieee_compliance, pi_multiple, arch, err_range;
// ports a, sin_cos, z, status).
//   sin_cos = 0: sine, 1: cosine.
//   pi_multiple = 1: z = sin/cos(pi * a);  pi_multiple = 0: z = sin/cos(a).
// Accuracy contract (library-defined, see doc/families/fp.md): z is
// faithfully rounded -- one of the two floating-point neighbours of the
// exact result, and exactly it when representable.
//   Exact results: pi_multiple = 1, 2a an integer (0 or +-1);
//   pi_multiple = 0, a = +-0 only. Exact zeros: sin(pi*n) and sin(+-0) =
//   0 with the sign of a (sine is odd); cos(pi*(n+1/2)) = +0.
//   Specials: NaN -> canonical qNaN (invalid for an sNaN); +-inf -> qNaN
//   with invalid; cos(+-0) = 1.
//   status: inexact = the result is not exact; tiny = z subnormal (sine of
//   a tiny a); zero = z is +-0; huge and infinity never.
//   ieee_compliance, arch and err_range are accepted and ignored.
//   sig_width <= 58 (96-entry CORDIC table); pi_multiple = 0 also needs
//   exp_width <= 11 (1280 bits of 1/pi).
// Architecture.
//   1. Reduction to r = |a|/pi mod 2 (half turns), FRX fraction bits.
//      pi_multiple = 1: |a| mod 2, exact with FRX = T + sig_width + 1
//      whenever |a| >= 2^-T, T = ceil((P+5)/2).
//      pi_multiple = 0: mantissa x a window of L = P + FRX + 3 bits of 1/pi
//      chosen by the exponent (Payne-Hanek), FRX = 2P + 18; error below
//      2^-(FRX-1). The reduced angle can come close to a multiple of pi/2:
//      a continued-fraction bound gives dist(2a/pi, Z) >= 2^-(P+10) for
//      fp(2,3), fp(3,4), fp16, bfloat16, fp32 and fp64 (worst 2^-61.54 at
//      fp64, E = 797), so w below keeps P+5 correct bits. Other formats
//      are not covered by that bound.
//   2. Fold: r = n + t, n the nearest integer, so sin(pi r) = (-1)^n
//      sin(pi t) and cos(pi r) = (-1)^n sin(pi(1/2 - |t|)): z = +-sin(pi w),
//      w in [0, 1/2].
//   3. sin(pi w): w < 2^-T -> pi w (1 - eps), eps < 2^-(P+4), a
//      (P+4) x (P+7)-bit product; a tiny sine argument (|a| below 2^-T,
//      or 2^-Ts for radians, where sin a = a(1 - eps)) uses a itself;
//      otherwise a quarter-turn CORDIC (as DW_sincos), N = T + P + 4
//      steps, absolute error < 2^-(T+P+2), relative < 2^-(P+3).
//   4. A sticky 1 marks the value inexact; cip_fp_rnd rounds it to
//      nearest-even.
module DW_fp_sincos #(parameter sig_width = 23, parameter exp_width = 8,
                      parameter ieee_compliance = 0, parameter pi_multiple = 1,
                      parameter arch = 0, parameter err_range = 1) (
  input  [sig_width+exp_width:0] a,
  input                          sin_cos,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer WD   = sig_width + exp_width + 1;
  localparam integer P    = sig_width + 1;
  localparam integer BIAS = (1 << (exp_width - 1)) - 1;
  localparam integer T    = (P + 6) / 2;
  localparam integer TS   = (P + 5) / 2;          // radians: sin a = a below 2^-TS
  localparam integer RAD  = (pi_multiple == 0);
  localparam integer FRX  = RAD ? 2 * P + 18 : T + sig_width + 1;
  localparam integer L    = P + FRX + 3;           // radians: window of 1/pi
  localparam integer KB   = 1280;
  localparam integer N    = T + P + 4;
  localparam integer W    = N + 2 + $clog2(N);
  localparam integer ZW   = W + 2;
  localparam integer XW   = W + 3;
  localparam integer ZT   = ZW + 3;
  localparam integer EW   = exp_width + $clog2(KB + FRX + W + 8) + 3;
  localparam integer MW   = P + 4;
  localparam integer G    = P + 6;                 // fraction bits of pi/2
  localparam integer WS   = FRX - T;               // bits of a w below 2^-T

  // ---- decode
  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [sig_width:0]   ma, mn;
  wire [EW-1:0]        en;
  cip_fp_dec #(sig_width, exp_width) u_d (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(.sig_width(sig_width), .exp_width(exp_width), .EW(EW)) u_n (.e(ea), .m(ma), .mn(mn), .en(en));
  localparam [EW-1:0] BW = BIAS;

  // ---- 1. reduction: X = r with FRX fraction bits; tinyA = use a itself
  wire [FRX:0] X;
  wire         lost, tinyA;
  generate
    if (RAD == 0) begin : g_pi
      localparam [EW-1:0] SH0 = FRX - BIAS - sig_width;
      localparam integer  SB  = $clog2(FRX + 1);
      wire [EW-1:0]  sh    = {{(EW-exp_width){1'b0}}, ea} + SH0;   // weight shift of a's LSB
      wire           shn   = sh[EW-1];
      wire           shbig = ~shn & (sh > FRX);                     // a is an even integer
      wire [P+FRX:0] mw    = {{(FRX+1){1'b0}}, ma} << sh[SB-1:0];
      assign X     = (shn | shbig) ? {(FRX+1){1'b0}} : mw[FRX:0];
      assign lost  = shn & ~za;                                     // |a| < 2^-T
      assign tinyA = lost & ~sin_cos;
    end else begin : g_rad
      // window: Cw = floor(2^(E+L-1) / pi) mod 2^L, E = e - bias - sig_width
      wire [KB-1:0] cpi;
      cip_fx_invpi u_ip (.c(cpi));
      localparam [EW-1:0] S0 = KB - L + 1 + BIAS + sig_width;
      localparam integer  SB = $clog2(KB + 1);
      wire [EW-1:0]  sr   = S0 - {{(EW-exp_width){1'b0}}, ea};      // KB - (E + L - 1)
      wire           srn  = sr[EW-1];                               // window above 1/pi's top: never (exp_width <= 11)
      wire           srbig = ~srn & (sr >= KB);
      wire [KB-1:0]  cs   = cpi >> sr[SB-1:0];
      wire [L-1:0]   cw   = (srn | srbig) ? {L{1'b0}} : cs[L-1:0];
      wire [P+L-1:0] pr   = ma * cw;                                // |a|/pi * 2^(L-1)
      assign X     = pr[L-1-FRX +: FRX+1];
      assign lost  = 1'b0;
      // |a| < 2^-TS: biased exponent of mn below bias - TS
      localparam [EW-1:0] ETS = BIAS - TS;
      assign tinyA = ~za & ~sin_cos & ($signed(en) < $signed(ETS));
    end
  endgenerate

  // ---- 2. fold: n = nearest integer of r (ties up), t = r - n, w in [0, 1/2]
  wire [FRX+1:0] u    = {1'b0, X} + ({{(FRX+1){1'b0}}, 1'b1} << (FRX - 1));
  wire           nodd = u[FRX];
  wire [FRX-1:0] f    = u[FRX-1:0];
  wire           tneg = ~f[FRX-1];
  localparam [FRX-1:0] HALF = {1'b1, {(FRX-1){1'b0}}};
  wire [FRX-1:0] at   = tneg ? (HALF - f) : (f - HALF);
  wire [FRX-1:0] w    = sin_cos ? (HALF - at) : at;
  wire           w0   = ~|w;
  wire           wh   = (w == HALF);
  wire           sfix = ~|w[FRX-1 -: T];             // w < 2^-T

  // ---- constants
  wire [N*ZW-1:0] c;
  wire [ZW-1:0]   k, pq;
  cip_fx_sctab #(.N(N), .Q(ZW)) u_tab (.c(c), .k(k), .p(pq));
  wire [G:0] pih = pq[ZW-1 -: G+1];                   // pi/2 * 2^G (truncated)

  // ---- 3a. small paths: pi * w, or a itself
  localparam integer CP = $clog2(WS + 1);
  wire [CP-1:0] lzw;
  cip_fp_lzc #(.W(WS), .CW(CP)) u_lzw (.a(w[WS-1:0]), .cnt(lzw));
  wire [WS-1:0] wn    = w[WS-1:0] << lzw;
  wire [MW-1:0] mnw;                                  // top MW bits of w, normalized
  generate
    if (WS >= MW) begin : g_wt
      assign mnw = wn[WS-1 -: MW];
    end else begin : g_wp
      assign mnw = {wn, {(MW-WS){1'b0}}};
    end
  endgenerate
  localparam [EW-1:0] EW0 = BIAS + WS - 1 - FRX;
  wire [EW-1:0]  ew   = EW0 - {{(EW-CP){1'b0}}, lzw};
  wire           useA = tinyA & (RAD == 0);           // pi*a for a tiny pi-multiple argument
  wire [MW-1:0]  ms   = useA ? {mn, 4'b0000} : mnw;
  wire [EW-1:0]  es   = useA ? en : ew;
  wire [MW+G:0]  pr2  = ms * pih;                     // in [1.57, 3.15) * 2^(MW-1+G)
  wire           ptop = pr2[MW+G];
  wire [MW-1:0]  Ms   = ptop ? pr2[MW+G -: MW] : pr2[MW+G-1 -: MW];
  wire [EW-1:0]  Es   = es + (ptop ? 2 : 1);

  // ---- 3b. CORDIC path: sin(pi w), angle 2w quarter turns at ZW bits
  wire [(N+1)*XW-1:0] xs, ys;
  wire [(N+1)*ZT-1:0] zs;
  assign xs[XW-1:0] = {3'b000, k[ZW-1 -: W]};
  assign ys[XW-1:0] = {XW{1'b0}};
  generate
    if (ZW >= FRX - 1) begin : g_zx                   // w_int / 2^(FRX-1), exact
      assign zs[ZT-1:0] = {{(ZT-ZW-1){1'b0}}, w, {(ZW-FRX+1){1'b0}}};
    end else begin : g_zt                             // truncated to ZW bits
      assign zs[ZT-1:0] = {2'b00, w[FRX-1 -: ZW+1]};
    end
  endgenerate
  genvar i;
  generate
    for (i = 0; i < N; i = i + 1) begin : g_it
      wire signed [XW-1:0] x  = xs[i*XW +: XW];
      wire signed [XW-1:0] y  = ys[i*XW +: XW];
      wire signed [ZT-1:0] zz = zs[i*ZT +: ZT];
      wire signed [XW-1:0] xh = x >>> i;
      wire signed [XW-1:0] yh = y >>> i;
      wire signed [ZT-1:0] ci = {3'b000, c[i*ZW +: ZW]};
      wire                 up = ~zz[ZT-1];
      assign xs[(i+1)*XW +: XW] = up ? x - yh : x + yh;
      assign ys[(i+1)*XW +: XW] = up ? y + xh : y - xh;
      assign zs[(i+1)*ZT +: ZT] = up ? zz - ci : zz + ci;
    end
  endgenerate
  wire [XW-1:0] yf  = ys[N*XW +: XW];
  wire [W:0]    yv  = yf[XW-1] ? {(W+1){1'b0}} : yf[W:0];
  localparam integer CY = $clog2(W + 2);
  wire [CY-1:0] lzy;
  cip_fp_lzc #(.W(W+1), .CW(CY)) u_lzy (.a(yv), .cnt(lzy));
  wire [W:0]    yn  = yv << lzy;
  wire [MW-1:0] Mc  = yn[W -: MW];
  wire [EW-1:0] Ec  = BW - {{(EW-CY){1'b0}}, lzy};

  // ---- 4. round
  wire sdir  = tinyA & RAD;                           // radians: sin a = a (1 - eps)
  wire spath = useA | (~lost & sfix);
  wire sg    = sin_cos ? nodd : (sa ^ nodd ^ tneg);
  wire [EW-1:0] Er = sdir ? en : spath ? Es : Ec;
  wire [MW-1:0] Mr = sdir ? {mn, 4'b0000} : spath ? Ms : Mc;
  wire [WD-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(MW), .EW(EW)) u_r (
    .s(sdir ? sa : sg), .E(Er), .M(Mr), .st(1'b1), .rnd(3'b000),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  // ---- exact results and specials
  wire ex0 = RAD ? (za & ~sin_cos) : (~lost & w0);    // +-0
  wire ex1 = RAD ? (za & sin_cos)  : (~lost & wh);    // +-1
  wire [WD-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire [WD-1:0] zero = {(~sin_cos & sa), {(WD-1){1'b0}}};
  wire [WD-1:0] one  = {(RAD ? 1'b0 : sg), 1'b0, {(exp_width-1){1'b1}}, {sig_width{1'b0}}};
  wire bad  = na | ia;
  wire spec = bad | ex0 | ex1;
  assign z = bad ? qnan : ex0 ? zero : ex1 ? one : zr;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, qa | (ia & ~na), 1'b0,
                   ~bad & (ex0 | (~spec & zf))};
endmodule
