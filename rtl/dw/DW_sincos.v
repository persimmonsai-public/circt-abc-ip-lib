// DW_sincos -- fixed-point sine / cosine.
//   Angle: theta = 2*pi * A / 2^A_width, A unsigned (a full turn; read as
//   two's complement, A is the same angle in units of pi).
//   SIN_COS = 0: WAVE = sin(theta), 1: cos(theta).
//   WAVE: two's complement with F = WAVE_width - 2 fraction bits, so -1.0
//   and +1.0 are exact.
//   Contract: faithful. |WAVE - E| < 1 ulp with E = sin/cos(theta) * 2^F,
//   i.e. WAVE is floor(E) or floor(E) + 1, and exactly E where E is an
//   integer (theta a multiple of pi/2).
//   arch and err_range are accepted and ignored (err_range = 2 would only
//   allow more error). Supported: 2 <= A_width, 2 <= WAVE_width <= 94.
// Architecture: the two top bits of A pick the quadrant; the rest, r in
// [0, 1) quarter turn, drives an N = F + 4 step rotation-mode CORDIC in
// quarter-turn units (constants from cip_fx_sctab) with W = F +
// clog2(N) + 6 fraction bits. Error budget: angle residual <= 2^-(F+3),
// datapath truncation and constants < 2^-(F+3), so the value before the
// final round to nearest is within 1/4 ulp, and the rounded WAVE within
// 3/4 ulp.
module DW_sincos #(parameter A_width = 24, parameter WAVE_width = 25,
                   parameter arch = 0, parameter err_range = 1) (
  input  [A_width-1:0]    A,
  input                   SIN_COS,
  output [WAVE_width-1:0] WAVE
);
  localparam integer F  = WAVE_width - 2;
  localparam integer N  = F + 4;                       // CORDIC steps
  localparam integer W  = F + $clog2(N) + 6;           // x, y fraction bits
  localparam integer ZW = W + 2;                       // z fraction bits (quarter turns)
  localparam integer XW = W + 3;                       // x, y: sign + 2 integer bits
  localparam integer ZT = ZW + 3;
  localparam integer RF = A_width - 2;                 // in-quadrant angle bits

  // constants: c[i] = atan(2^-i) in quarter turns, k = CORDIC inverse gain
  wire [N*ZW-1:0] c;
  wire [ZW-1:0]   k;
  cip_fx_sctab #(.N(N), .Q(ZW)) u_tab (.c(c), .k(k), .p());

  wire [1:0] q  = A[A_width-1 -: 2];
  wire [1:0] qs = q + {1'b0, SIN_COS};                // cos = sin(theta + quarter)

  // r in ZW fraction bits (exact, or truncated when RF > ZW)
  wire [ZW-1:0] r;
  generate
    if (RF == 0) begin : g_r0
      assign r = {ZW{1'b0}};
    end else if (RF <= ZW) begin : g_rext
      assign r = {A[RF-1:0], {(ZW-RF){1'b0}}};
    end else begin : g_rtrunc
      assign r = A[RF-1 -: ZW];
    end
  endgenerate

  wire [(N+1)*XW-1:0] xs, ys;
  wire [(N+1)*ZT-1:0] zs;
  assign xs[XW-1:0] = {3'b000, k[ZW-1 -: W]};          // K, truncated to W bits
  assign ys[XW-1:0] = {XW{1'b0}};
  assign zs[ZT-1:0] = {3'b000, r};
  genvar i;
  generate
    for (i = 0; i < N; i = i + 1) begin : g_it
      wire signed [XW-1:0] x  = xs[i*XW +: XW];
      wire signed [XW-1:0] y  = ys[i*XW +: XW];
      wire signed [ZT-1:0] z  = zs[i*ZT +: ZT];
      wire signed [XW-1:0] xh = x >>> i;
      wire signed [XW-1:0] yh = y >>> i;
      wire signed [ZT-1:0] ci = {3'b000, c[i*ZW +: ZW]};
      wire                 up = ~z[ZT-1];              // z >= 0: rotate forward
      assign xs[(i+1)*XW +: XW] = up ? x - yh : x + yh;
      assign ys[(i+1)*XW +: XW] = up ? y + xh : y - xh;
      assign zs[(i+1)*ZT +: ZT] = up ? z - ci : z + ci;
    end
  endgenerate

  wire signed [XW-1:0] cs = xs[N*XW +: XW];            // cos r
  wire signed [XW-1:0] sn = ys[N*XW +: XW];            // sin r
  wire signed [XW-1:0] v  = qs[0] ? cs : sn;
  // round to nearest at F bits: (v + half) >>> (W - F)
  localparam [XW-1:0] HALF = {{(XW-1){1'b0}}, 1'b1} << (W - F - 1);
  wire signed [XW-1:0] vr = (v + $signed(HALF)) >>> (W - F);
  wire signed [XW-1:0] o  = qs[1] ? -vr : vr;
  assign WAVE = o[WAVE_width-1:0];
endmodule
