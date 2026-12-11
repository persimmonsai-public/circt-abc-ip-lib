// cip_fp_sincos -- internal helper (carries no vendor name): the datapath of DW_fp_sincos, with an optional pipeline.
// DW_fp_sincos is this helper at stages = 1 (combinational); see its header for the function, the accuracy contract and
// the architecture.
//
// Pipeline (library-defined, not a DesignWare parameter): stages = S >= 1 cuts the datapath into S pipeline stages,
// S - 1 register ranks, latency S - 1 cycles (z and status for the a and sin_cos presented S - 1 enabled clocks
// earlier). circt-abc does not retime by default, so the registers are placed inside the logic here, at a best-effort balance:
// the datapath has 13 candidate cut points, and for each S the S - 1 ranks go to the cuts that minimize the longest
// stage under measured segment delays (the generated cut table below, tests/fp/gen_sincos_cuts.py); beyond 13 ranks,
// or S above the table, the extra ranks go after the rounding. The registers (cip_pipe_reg) load when en = 1 and have
// no reset. S = 1: no register, clk and en are ignored.
//   Cuts: A after decode and reduction, B after the fold (w); in the core (cip_fx_sinpi) C1 after the table and dt^2,
//   C2 after the coefficient products, D1 after g, D2 after the final product's partial products, D3 after it, E, F1
//   and F2 on the core's outputs (the generated table below was measured on an earlier core, with a square before
//   the table: still a valid, if no longer best, placement); G before the
//   rounding, H1 inside it (between cip_fp_rnd_pre and cip_fp_rnd_post: the shift and the decision, the increment),
//   H after it. The small-argument path runs alongside the core, staged at C1, C2 and D1. Above sig_width
//   23 (the CORDIC) the eight core cuts fall after every eighth of its iterations (the last after the normalization).
module cip_fp_sincos #(parameter sig_width = 23, parameter exp_width = 8, parameter pi_multiple = 1,
                       parameter stages = 1) (
  input                          clk,
  input                          en,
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
  localparam integer POLY = (P <= 24);             // table + polynomial core (else CORDIC)

  // ---- pipeline: register depth at each cut for S stages (from the generated table)
  // ---- generated cut table (tests/fp/gen_sincos_cuts.py; do not edit by hand)
  localparam integer SMAX = 16;
  localparam [832-1:0] TPOLY = {
    4'd3, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd2, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0};
  localparam [832-1:0] TCORD = {
    4'd3, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd2, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd0, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1,
    4'd0, 4'd0, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd1, 4'd1, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd1, 4'd1, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd1, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0,
    4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0, 4'd0};
  // ---- end of the generated cut table
  localparam integer S    = (stages < 1) ? 1 : stages;
  localparam integer SR   = (S > SMAX) ? SMAX : S;          // the table's row
  localparam integer XH   = S - SR;                         // extra ranks beyond the table: after the rounding
  localparam integer RB   = ((SR - 1) * 13) * 4;
  localparam [51:0]  ROW  = POLY ? TPOLY[RB +: 52] : TCORD[RB +: 52];
  localparam integer DA   = ROW[0 +: 4];
  localparam integer DB   = ROW[4 +: 4];
  localparam integer DC1  = ROW[8 +: 4];
  localparam integer DC2  = ROW[12 +: 4];
  localparam integer DD1  = ROW[16 +: 4];
  localparam integer DD2  = ROW[20 +: 4];
  localparam integer DD3  = ROW[24 +: 4];
  localparam integer DE   = ROW[28 +: 4];
  localparam integer DF1  = ROW[32 +: 4];
  localparam integer DF2  = ROW[36 +: 4];
  localparam integer DG   = ROW[40 +: 4];
  localparam integer DH1  = ROW[44 +: 4];
  localparam integer DH   = ROW[48 +: 4] + XH;
  localparam integer DLATE = DD2 + DD3 + DE + DF1 + DF2;    // the core's cuts after the small path's last stage (D1)

  // ---- decode
  wire sa0, za0, ia0, na0, qa0;
  wire [exp_width-1:0] ea;
  wire [sig_width:0]   ma, mn0;
  wire [EW-1:0]        en0;
  cip_fp_dec #(sig_width, exp_width) u_d (.a(a), .s(sa0), .e(ea), .m(ma), .zero(za0), .inf(ia0), .nan(na0), .snan(qa0));
  cip_fp_norm #(.sig_width(sig_width), .exp_width(exp_width), .EW(EW)) u_n (.e(ea), .m(ma), .mn(mn0), .en(en0));
  localparam [EW-1:0] BW = BIAS;

  // ---- 1. reduction: X = r with FRX fraction bits; tinyA = use a itself
  wire [FRX:0] X0;
  wire         lost0, tinyA0;
  generate
    if (RAD == 0) begin : g_pi
      localparam [EW-1:0] SH0 = FRX - BIAS - sig_width;
      localparam integer  SB  = $clog2(FRX + 1);
      wire [EW-1:0]  sh    = {{(EW-exp_width){1'b0}}, ea} + SH0;   // weight shift of a's LSB
      wire           shn   = sh[EW-1];
      wire           shbig = ~shn & (sh > FRX);                     // a is an even integer
      wire [P+FRX:0] mw    = {{(FRX+1){1'b0}}, ma} << sh[SB-1:0];
      assign X0     = (shn | shbig) ? {(FRX+1){1'b0}} : mw[FRX:0];
      assign lost0  = shn & ~za0;                                   // |a| < 2^-T
      assign tinyA0 = lost0 & ~sin_cos;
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
      assign X0     = pr[L-1-FRX +: FRX+1];
      assign lost0  = 1'b0;
      // |a| < 2^-TS: biased exponent of mn below bias - TS
      localparam [EW-1:0] ETS = BIAS - TS;
      assign tinyA0 = ~za0 & ~sin_cos & ($signed(en0) < $signed(ETS));
    end
  endgenerate

  // ---- cut A
  localparam integer XA = 8 + P + EW;              // sa, za, ia, na, qa, sin_cos, lost, tinyA, mn, en
  wire [FRX:0]   X;
  wire           sa, za, ia, na, qa, sc, lost, tinyA;
  wire [sig_width:0] mn;
  wire [EW-1:0]  en1;
  cip_pipe_reg #(.width(FRX + 1 + XA), .depth(DA), .stall_mode(1), .rst_mode(0)) u_ra (.clk(clk), .rst_n(1'b1), .en(en),
    .d({X0, sa0, za0, ia0, na0, qa0, sin_cos, lost0, tinyA0, mn0, en0}),
    .q({X, sa, za, ia, na, qa, sc, lost, tinyA, mn, en1}));

  // ---- 2. fold: n = nearest integer of r (ties up), t = r - n, w in [0, 1/2]. With x = frac(r): n odd = r's integer
  //      bit xor (x >= 1/2), t < 0 iff x >= 1/2, |t| = min(x, 1 - x); for the cosine w = 1/2 - |t| = |x - 1/2|. Both are
  //      y or 1 - y with y = x (sine) or x xor 1/2 (cosine), chosen by y's top bit: one conditional negation.
  localparam [FRX-1:0] HALF = {1'b1, {(FRX-1){1'b0}}};
  wire           xt    = X[FRX-1];
  wire           nodd0 = X[FRX] ^ xt;
  wire           tneg0 = xt;
  wire [FRX-1:0] y     = {xt ^ sc, X[FRX-2:0]};
  wire [FRX-1:0] w0v   = y[FRX-1] ? (~y + 1'b1) : y;

  // ---- cut B
  wire [FRX-1:0] w;
  wire           nodd, tneg, sab, zab, iab, nab, qab, scb, lostb, tinyAb;
  wire [sig_width:0] mnb;
  wire [EW-1:0]  enb;
  cip_pipe_reg #(.width(FRX + 2 + XA), .depth(DB), .stall_mode(1), .rst_mode(0)) u_rb (.clk(clk), .rst_n(1'b1), .en(en),
    .d({w0v, nodd0, tneg0, sa, za, ia, na, qa, sc, lost, tinyA, mn, en1}),
    .q({w, nodd, tneg, sab, zab, iab, nab, qab, scb, lostb, tinyAb, mnb, enb}));
  wire           w0   = ~|w;
  wire           wh   = (w == HALF);
  wire           sfix = ~|w[FRX-1 -: T];             // w < 2^-T

  // ---- constants
  wire [N*ZW-1:0] c;
  wire [ZW-1:0]   k, pq;
  cip_fx_sctab #(.N(N), .Q(ZW)) u_tab (.c(c), .k(k), .p(pq));
  wire [G:0] pih = pq[ZW-1 -: G+1];                   // pi/2 * 2^G (truncated)

  // ---- 3a. small paths: pi * w, or a itself, staged at C1 (the normalized w), C2 (the partial products), D1 (the
  //      product); with the rest of what the rounding and the specials need, carried alongside the core
  wire sdir0  = tinyAb & RAD;                         // radians: sin a = a (1 - eps)
  wire sg0    = scb ? nodd : (sab ^ nodd ^ tneg);
  wire ex00   = RAD ? (zab & ~scb) : (~lostb & w0);   // +-0
  wire ex10   = RAD ? (zab & scb)  : (~lostb & wh);   // +-1
  localparam integer XF = 9 + P + EW;                 // sdir, useA, sfix&~lost, sg, ex0, ex1, sa, sc, ia, na, qa ... (below)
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
  wire           useA0 = tinyAb & (RAD == 0);         // pi*a for a tiny pi-multiple argument
  wire [MW-1:0]  ms0  = useA0 ? {mnb, 4'b0000} : mnw;
  wire [EW-1:0]  es0  = useA0 ? enb : ew;
  wire           sfx0 = ~lostb & sfix;
  localparam integer XQ = 11 + P + EW;                // sdir, useA, sfx, sg, ex0, ex1, sa, sc, ia, na, qa, mn, en
  wire [MW-1:0]  ms1;
  wire [EW-1:0]  es1, en2;
  wire           sdir1, useA1, sfx1, sg1, ex01, ex11, sa1, sc1, ia1, na1, qa1;
  wire [sig_width:0] mn2;
  cip_pipe_reg #(.width(MW + EW + XQ), .depth(DC1), .stall_mode(1), .rst_mode(0)) u_rs1 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({ms0, es0, sdir0, useA0, sfx0, sg0, ex00, ex10, sab, scb, iab, nab, qab, mnb, enb}),
    .q({ms1, es1, sdir1, useA1, sfx1, sg1, ex01, ex11, sa1, sc1, ia1, na1, qa1, mn2, en2}));
  localparam integer KP = (G + 1) / 2;                // split of pi/2 in the product
  wire [MW+KP-1:0]      pl0 = ms1 * pih[KP-1:0];
  wire [MW+G+1-KP-1:0]  ph0 = ms1 * pih[G:KP];
  wire [MW+KP-1:0]      pl;
  wire [MW+G+1-KP-1:0]  ph;
  wire [EW-1:0]  es2, en3;
  wire           sdir2, useA2, sfx2, sg2, ex02, ex12, sa2, sc2, ia2, na2, qa2;
  wire [sig_width:0] mn3;
  cip_pipe_reg #(.width(2 * MW + G + 1 + EW + XQ), .depth(DC2), .stall_mode(1), .rst_mode(0)) u_rs2 (.clk(clk),
    .rst_n(1'b1), .en(en), .d({pl0, ph0, es1, sdir1, useA1, sfx1, sg1, ex01, ex11, sa1, sc1, ia1, na1, qa1, mn2, en2}),
    .q({pl, ph, es2, sdir2, useA2, sfx2, sg2, ex02, ex12, sa2, sc2, ia2, na2, qa2, mn3, en3}));
  wire [MW+G:0]  pr2  = {ph, {KP{1'b0}}} + {{(G+1-KP){1'b0}}, pl};    // in [1.57, 3.15) * 2^(MW-1+G)
  wire           ptop = pr2[MW+G];
  wire [MW-1:0]  Ms0  = ptop ? pr2[MW+G -: MW] : pr2[MW+G-1 -: MW];
  wire [EW-1:0]  Es0  = es2 + (ptop ? 2 : 1);
  wire           spath0 = useA2 | sfx2;
  localparam integer XS = MW + EW + 10 + P + EW;      // Ms, Es, sdir, spath, sg, ex0, ex1, sa, sc, ia, na, qa, mn, en
  wire [MW-1:0] Ms;
  wire [EW-1:0] Es, enc;
  wire          sdir, spath, sg, ex0, ex1, sac, scc, iac, nac, qac;
  wire [sig_width:0] mnc;
  cip_pipe_reg #(.width(XS), .depth(DD1 + DLATE), .stall_mode(1), .rst_mode(0)) u_rs (.clk(clk), .rst_n(1'b1), .en(en),
    .d({Ms0, Es0, sdir2, spath0, sg2, ex02, ex12, sa2, sc2, ia2, na2, qa2, mn3, en3}),
    .q({Ms, Es, sdir, spath, sg, ex0, ex1, sac, scc, iac, nac, qac, mnc, enc}));

  // ---- 3b. sin(pi w) for w >= 2^-T: Mc (MW bits, leading 1) and its biased exponent Ec; cuts C .. F inside
  wire [MW-1:0] Mc;
  wire [EW-1:0] Ec;
  generate
    if (POLY) begin : g_poly
      // table + degree-2 polynomial (cip_fx_sinpi, made for binary32: its error is below 0.2 ulp of a binary32
      // result, so of any narrower format too); w with at least 39 fraction bits (padded when FRX < 39; the radian
      // reduction's FRX = 2P + 18 bits all go to the product)
      localparam integer WI = (FRX < 39) ? 39 : FRX;
      wire [WI-1:0] wx;
      if (FRX < 39) begin : g_wpad
        assign wx = {w, {(39-FRX){1'b0}}};
      end else begin : g_wfull
        assign wx = w;
      end
      localparam integer CL = $clog2(WI + 1);
      wire [27:0]   msp;                              // sin(pi w) ~ msp 2^-27 2^-lzs (normalized inside)
      wire [CL-1:0] lzs;
      cip_fx_sinpi #(.WI(WI), .CL(CL), .DC1(DC1), .DC2(DC2), .DD1(DD1), .DD2(DD2), .DD3(DD3), .DE(DE), .DF1(DF1),
        .DF2(DF2)) u_sp (.clk(clk), .en(en), .w(wx),
        .mn(msp), .lz(lzs));
      assign Mc = msp[27 -: MW];
      assign Ec = BW - {{(EW-CL){1'b0}}, lzs};
    end else begin : g_cordic
      // quarter-turn CORDIC at ZW bits (angle 2w quarter turns); the core cuts after every eighth of the iterations
      wire [(N+1)*XW-1:0] xs, ys;
      wire [(N+1)*ZT-1:0] zs;
      assign xs[XW-1:0] = {3'b000, k[ZW-1 -: W]};
      assign ys[XW-1:0] = {XW{1'b0}};
      if (ZW >= FRX - 1) begin : g_zx                   // w_int / 2^(FRX-1), exact
        assign zs[ZT-1:0] = {{(ZT-ZW-1){1'b0}}, w, {(ZW-FRX+1){1'b0}}};
      end else begin : g_zt                             // truncated to ZW bits
        assign zs[ZT-1:0] = {2'b00, w[FRX-1 -: ZW+1]};
      end
      genvar i;
      for (i = 0; i < N; i = i + 1) begin : g_it
        wire signed [XW-1:0] x  = xs[i*XW +: XW];
        wire signed [XW-1:0] y  = ys[i*XW +: XW];
        wire signed [ZT-1:0] zz = zs[i*ZT +: ZT];
        wire signed [XW-1:0] xh = x >>> i;
        wire signed [XW-1:0] yh = y >>> i;
        wire signed [ZT-1:0] ci = {3'b000, c[i*ZW +: ZW]};
        wire                 up = ~zz[ZT-1];
        wire [XW-1:0] xn = up ? x - yh : x + yh;
        wire [XW-1:0] yn = up ? y + xh : y - xh;
        wire [ZT-1:0] zn = up ? zz - ci : zz + ci;
        localparam integer DI = (i + 1 == (1 * N) / 8) ? DC1 : (i + 1 == (2 * N) / 8) ? DC2 : (i + 1 == (3 * N) / 8) ? DD1 :
                                (i + 1 == (4 * N) / 8) ? DD2 : (i + 1 == (5 * N) / 8) ? DD3 : (i + 1 == (6 * N) / 8) ? DE :
                                (i + 1 == (7 * N) / 8) ? DF1 : 0;
        cip_pipe_reg #(.width(2 * XW + ZT), .depth(DI), .stall_mode(1), .rst_mode(0)) u_ri (.clk(clk), .rst_n(1'b1),
          .en(en), .d({xn, yn, zn}), .q({xs[(i+1)*XW +: XW], ys[(i+1)*XW +: XW], zs[(i+1)*ZT +: ZT]}));
      end
      wire [XW-1:0] yf  = ys[N*XW +: XW];
      wire [W:0]    yv  = yf[XW-1] ? {(W+1){1'b0}} : yf[W:0];
      localparam integer CY = $clog2(W + 2);
      wire [CY-1:0] lzy;
      cip_fp_lzc #(.W(W+1), .CW(CY)) u_lzy (.a(yv), .cnt(lzy));
      wire [W:0]    ynn = yv << lzy;
      wire [MW-1:0] Mc0 = ynn[W -: MW];
      wire [EW-1:0] Ec0 = BW - {{(EW-CY){1'b0}}, lzy};
      cip_pipe_reg #(.width(MW + EW), .depth(DF2), .stall_mode(1), .rst_mode(0)) u_rf (.clk(clk), .rst_n(1'b1), .en(en),
        .d({Mc0, Ec0}), .q({Mc, Ec}));
    end
  endgenerate

  // ---- path select, cut G
  wire [EW-1:0] Er0 = sdir ? enc : spath ? Es : Ec;
  wire [MW-1:0] Mr0 = sdir ? {mnc, 4'b0000} : spath ? Ms : Mc;
  wire          sr0 = sdir ? sac : sg;
  localparam integer XG = 8;                          // ex0, ex1, sg, sa, sc, ia, na, qa
  wire [EW-1:0] Er;
  wire [MW-1:0] Mr;
  wire          srr, ex0g, ex1g, sgg, sag, scg, iag, nag, qag;
  cip_pipe_reg #(.width(EW + MW + 1 + XG), .depth(DG), .stall_mode(1), .rst_mode(0)) u_rg (.clk(clk), .rst_n(1'b1),
    .en(en), .d({Er0, Mr0, sr0, ex0, ex1, sg, sac, scc, iac, nac, qac}),
    .q({Er, Mr, srr, ex0g, ex1g, sgg, sag, scg, iag, nag, qag}));

  // ---- 4. round: cip_fp_rnd_pre, cut H1, cip_fp_rnd_post, cut H
  wire          mzr0, denr0, incr0, lostr0, tzr0;
  wire [EW-1:0] efr0;
  wire [sig_width:0] keptr0;
  cip_fp_rnd_pre #(.sig_width(sig_width), .exp_width(exp_width), .MW(MW), .EW(EW)) u_rp (
    .s(srr), .E(Er), .M(Mr), .st(1'b1), .rnd(3'b000), .mz(mzr0), .den(denr0), .ef(efr0), .kept(keptr0), .inc(incr0),
    .lost(lostr0), .tz(tzr0));
  wire          mzr, denr, incr, lostr, tzr, srh;
  wire [EW-1:0] efr;
  wire [sig_width:0] keptr;
  wire ex0m, ex1m, sgm, sam, scm, iam, nam, qam;
  cip_pipe_reg #(.width(EW + P + 6 + XG), .depth(DH1), .stall_mode(1), .rst_mode(0)) u_rh1 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({efr0, keptr0, mzr0, denr0, incr0, lostr0, tzr0, srr, ex0g, ex1g, sgg, sag, scg, iag, nag, qag}),
    .q({efr, keptr, mzr, denr, incr, lostr, tzr, srh, ex0m, ex1m, sgm, sam, scm, iam, nam, qam}));
  wire [WD-1:0] zr0;
  wire hg0, tn0, ix0, zf0, nf0;
  cip_fp_rnd_post #(.sig_width(sig_width), .exp_width(exp_width), .EW(EW)) u_rq (
    .s(srh), .rnd(3'b000), .mz(mzr), .den(denr), .ef(efr), .kept(keptr), .inc(incr), .lost(lostr), .tz(tzr),
    .z(zr0), .huge(hg0), .tiny(tn0), .inexact(ix0), .zero(zf0), .inf(nf0));
  wire [WD-1:0] zr;
  wire hg, tn, ix, zf, ex0h, ex1h, sgh, sah, sch, iah, nah, qah;
  cip_pipe_reg #(.width(WD + 4 + XG), .depth(DH), .stall_mode(1), .rst_mode(0)) u_rh (.clk(clk), .rst_n(1'b1),
    .en(en), .d({zr0, hg0, tn0, ix0, zf0, ex0m, ex1m, sgm, sam, scm, iam, nam, qam}),
    .q({zr, hg, tn, ix, zf, ex0h, ex1h, sgh, sah, sch, iah, nah, qah}));

  // ---- exact results and specials
  wire [WD-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire [WD-1:0] zero = {(~sch & sah), {(WD-1){1'b0}}};
  wire [WD-1:0] one  = {(RAD ? 1'b0 : sgh), 1'b0, {(exp_width-1){1'b1}}, {sig_width{1'b0}}};
  wire bad  = nah | iah;
  wire spec = bad | ex0h | ex1h;
  assign z = bad ? qnan : ex0h ? zero : ex1h ? one : zr;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, qah | (iah & ~nah), 1'b0,
                   ~bad & (ex0h | (~spec & zf))};
endmodule
