#!/usr/bin/env python3
"""Generate rtl/dw/cip_fx_sinpi.v: sin(pi w) for w in [0, 1/2) by a table and a degree-2 polynomial, the core of
DW_fp_sincos for sig_width <= 23 (doc/families/fp.md).

    python3 tests/fp/gen_sinpi.py            # rewrites rtl/dw/cip_fx_sinpi.v (and checks it)

Method. sin(pi w) = w * g(u), u = w^2 in [0, 1/4), g(u) = sin(pi sqrt(u)) / sqrt(u) = sum_k (-1)^k pi^(2k+1) u^k / (2k+1)!,
a smooth function on [2, pi]. Writing it as w * g(u) keeps the relative accuracy of w for small w (no separate small-angle
path). [0, 1/4) is cut into 2^K segments of u; on each, g(u0 + x) ~ c0 + c1 x + c2 x^2, the polynomial interpolating g at the
three Chebyshev nodes of the segment. The datapath (all fixed point, truncating):

    wt = w >> (WI - WF)                      w: WI fraction bits in; WF kept for the square
    u  = (wt * wt) >> (2 WF - UF)            UF fraction bits; u < 1/4
    i  = u >> DB, d = u mod 2^DB             DB = UF - 2 - K: the segment and the offset in it
    g  = c0' - (c1 * d) >> S1 + (c2 * dt * dt) >> S2      dt = d >> (DB - D2): the top D2 bits of d;
                                             c1 is stored as a magnitude (g decreases); g has GF fraction bits
    lzw = leading zeros of w, wn = top WN bits of w << lzw      (in parallel with the square and the table)
    v  = wn * g in [1, pi)                   so one bit of normalization: t = (v >= 2)
    mn = the top MW bits of v (from 2^t), lz = lzw - t         sin(pi w) ~ mn 2^-(MW-1) 2^-lz

Arithmetic: Python's decimal module at 60 significant digits (pi from Machin's formula as gen_sctab.py, g from its series,
whose truncation error at 30 terms is below 10^-50). Coefficients are rounded to nearest at their widths.

Check: the integer datapath above is evaluated at every segment edge (and its neighbours), at both ends and at random points
spread log-uniformly over [2^-15, 1/2); the error of m, normalized to M = 28 bits by truncation, against sin(pi w) (double
precision, error < 2^-52 relative) must stay below MAXERR ulp of a binary32 result (0.5 ulp keeps a nearest rounding
faithful). The script refuses to write the file otherwise.
"""
import math
import random
from decimal import Decimal, getcontext
from pathlib import Path

getcontext().prec = 60

# ---- the configuration (binary32: P = 24, w with WI = 39 fraction bits as DW_fp_sincos's FRX at sig_width 23)
WI, K, WF, UF = 39, 6, 30, 30
C0F, C1F, C2F = 29, 22, 14          # coefficient fraction bits
D2, GF = 12, 28                     # bits of d squared; fraction bits of g
MW = 28                             # mantissa bits handed to the rounding (P + 4)
WN = 30                             # bits of the normalized w in the product
MAXERR = 0.3                        # ulp; measured about 0.2
KS, KF = 15, 15                     # split of the square's second operand, of g in wn * g (pipelining only: exact)

UB = 2 + K
DB = UF - UB
S1 = C1F + UF - GF
D2S = DB - D2
S2 = C2F + 2 * (UF - D2S) - GF


def pi_decimal():
    def atan_inv(n):                # atan(1/n), alternating series
        x = Decimal(1) / n
        x2, s, t, k = x * x, Decimal(0), x, 1
        while True:
            term = t / k
            if term < Decimal(10) ** -58:
                break
            s += term if (k // 2) % 2 == 0 else -term
            t *= x2
            k += 2
        return s
    return 4 * (4 * atan_inv(5) - atan_inv(239))


PI = pi_decimal()


def g_dec(u):
    s, term, k = Decimal(0), PI, 0
    pi2 = PI * PI
    while k < 30:
        s += term
        k += 1
        term = -term * pi2 * u / ((2 * k) * (2 * k + 1))
    return s


def coefficients():
    h = Decimal(1) / (1 << UB)
    r3 = Decimal(3).sqrt()
    nodes = [h / 2 * (1 - r3 / 2), h / 2, h / 2 * (1 + r3 / 2)]        # Chebyshev nodes of [0, h]
    out = []
    for k in range(1 << K):
        u0 = k * h
        x0, x1, x2 = nodes
        y0, y1, y2 = (g_dec(u0 + x) for x in nodes)
        # Newton divided differences -> c0 + c1 x + c2 x^2
        f01 = (y1 - y0) / (x1 - x0)
        f12 = (y2 - y1) / (x2 - x1)
        f012 = (f12 - f01) / (x2 - x0)
        c2 = f012
        c1 = f01 - f012 * (x0 + x1)
        c0 = y0 - f01 * x0 + f012 * x0 * x1
        q = lambda v, f: int((v * (1 << f)).to_integral_value())          # round half even at 60 digits: ties never occur
        out.append((q(c0, C0F), q(-c1, C1F), q(c2, C2F)))
    return out


TAB = coefficients()
B0 = max(c[0] for c in TAB).bit_length()
B1 = max(c[1] for c in TAB).bit_length()
B2 = max(c[2] for c in TAB).bit_length()
assert all(c[1] >= 0 and c[2] >= 0 for c in TAB)


def core(w):
    """the RTL datapath on one w (WI fraction bits); returns (mn, lz): sin(pi w) ~ mn 2^-(MW-1) 2^-lz"""
    if w >> (WI - 1):                                   # w = 1/2: exactly 1
        return 1 << (MW - 1), 0
    wt = w >> (WI - WF)
    u = (wt * wt) >> (2 * WF - UF)
    i, d = u >> DB, u & ((1 << DB) - 1)
    c0, c1, c2 = TAB[i]
    dt = d >> D2S
    gv = (c0 >> (C0F - GF)) - ((c1 * d) >> S1) + ((c2 * dt * dt) >> S2)
    lzw = WI - w.bit_length()
    wn = (w << lzw) >> (WI - WN)                        # WN bits, value in [1/2, 1) at WN fraction bits
    v = wn * gv                                         # WN + GF fraction bits, in [1, pi)
    t = (v >> (WN + GF + 1)) & 1
    mn = v >> (WN + GF + t - (MW - 1))
    return mn, lzw - t


def check():
    worst = 0.0
    rnd = random.Random(1)
    pts = {1 << (WI - 15), (1 << (WI - 1)) - 1, 1 << (WI - 1)}
    for k in range(1, 1 << K):                      # segment edges of u and their neighbours
        e = math.isqrt(k << (2 * WI - UB))
        pts.update({e - 1, e, e + 1})
    for _ in range(200_000):
        pts.add(int(2 ** rnd.uniform(-15, -1) * (1 << WI)))
    for w in pts:
        if not (1 << (WI - 15)) <= w <= (1 << (WI - 1)):
            continue
        mn, lz = core(w)
        assert mn >> (MW - 1) == 1 and lz >= 0
        approx = mn * 2.0 ** (-(MW - 1) - lz)
        exact = math.sin(math.pi * w / 2 ** WI)
        ulp = 2.0 ** (math.floor(math.log2(exact)) - 23)
        worst = max(worst, abs(approx - exact) / ulp)
    return worst


def main():
    worst = check()
    print(f"cip_fx_sinpi: {1 << K} entries x ({B0} + {B1} + {B2}) bits; max error before rounding {worst:.4f} ulp "
          f"(limit {MAXERR})")
    if worst >= MAXERR:
        raise SystemExit("error above the limit: not written")
    rows = "\n".join(f"      {K}'d{i}: t = {{{B0}'d{c0}, {B1}'d{c1}, {B2}'d{c2}}};"
                     for i, (c0, c1, c2) in enumerate(TAB))
    CL = (WI + 1).bit_length()
    K1, K2 = DB // 2, D2              # splits of d in c1 d, of dt^2 in c2 dt^2
    v = f"""// cip_fx_sinpi -- sin(pi w), w in [0, 1/2], by a table and a degree-2 polynomial (internal helper of
// DW_fp_sincos for sig_width <= 23).
// GENERATED by tests/fp/gen_sinpi.py; edit the generator, not this file.
//
// sin(pi w) = w * g(w^2), g(u) = sin(pi sqrt u) / sqrt u: on {1 << K} segments of u in [0, 1/4), g = c0 - c1 d + c2 d^2
// (interpolation at the segment's Chebyshev nodes; c1 stored as a magnitude). w is normalized (its leading-zero count
// lzw) in parallel with the square and the table, so the product w * g needs one bit of normalization only.
// Out: mn ({MW} bits, leading 1) and lz with sin(pi w) ~ mn 2^-{MW - 1} 2^-lz; error below {MAXERR} ulp of a binary32 result
// (checked by the generator). w = 1/2 (u = 1/4, past the table) gives exactly 1: DW_fp_sincos reaches it for cos(pi a)
// with a tiny a, whose bits the reduction drops. w = 0 is out of range (the caller's exact case).
// WI >= {WI}: w may carry more fraction bits (the radian reduction's); the square and the table use its top {WF}.
// Pipelining (cip_fp_sincos): eight register depths, each a cip_pipe_reg chain (enabled by en, no reset): DC1 after the
// square's two partial products (and the count of w), DC2 after their sum, DD1 after the table and dt^2, DD2 after the
// partial products of c1 d and c2 dt^2, DD3 after their sums, DE after g, DF1 after the partial products of wn g, DF2
// on the outputs. A product split into two partial products (one per half of an operand) and summed in the next
// segment is exact. All 0: combinational.
module cip_fx_sinpi #(parameter WI = {WI}, parameter CL = $clog2(WI + 1),
                      parameter DC1 = 0, parameter DC2 = 0, parameter DD1 = 0, parameter DD2 = 0, parameter DD3 = 0,
                      parameter DE = 0, parameter DF1 = 0, parameter DF2 = 0) (
  input            clk,
  input            en,
  input  [WI-1:0]  w,
  output [{MW - 1}:0]    mn,
  output [CL-1:0]  lz
);
  localparam integer XC = {WN} + CL + 1;                          // normalized w, its count, w = 1/2: every later segment
  // segment C1: the square's partial products, the normalized w
  wire [{WF - 1}:0]     wt = w[WI-1 -: {WF}];
  wire [{WF + KS - 1}:0]   sl0 = wt * wt[{KS - 1}:0];
  wire [{2 * WF - KS - 1}:0] sh0 = wt * wt[{WF - 1}:{KS}];
  wire [CL-1:0] lzw0;
  cip_fp_lzc #(.W(WI), .CW(CL)) u_lzw (.a(w), .cnt(lzw0));
  wire [WI-1:0] wsh = w << lzw0;
  wire [{WN - 1}:0] wn0 = wsh[WI-1 -: {WN}];
  wire          wh0 = w[WI-1];                                  // w = 1/2
  wire [{WF + KS - 1}:0]   sl;
  wire [{2 * WF - KS - 1}:0] sh;
  wire [XC-1:0] xc1;
  cip_pipe_reg #(.width({(WF + KS) + (2 * WF - KS)} + XC), .depth(DC1), .stall_mode(1), .rst_mode(0)) u_rc1 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({{sl0, sh0, wn0, lzw0, wh0}}), .q({{sl, sh, xc1}}));
  // segment C2: the square
  wire [{2 * WF - 1}:0] sq = {{sh, {KS}'b0}} + {{{WF - KS}'b0, sl}};
  wire [{UF - 1}:0] u0 = sq[{2 * WF - 1}:{2 * WF - UF}];
  wire [{UF - 1}:0] u;
  wire [XC-1:0] xc;
  cip_pipe_reg #(.width({UF} + XC), .depth(DC2), .stall_mode(1), .rst_mode(0)) u_rc2 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({{u0, xc1}}), .q({{u, xc}}));
  // segment D1: the table, dt^2
  wire [{K - 1}:0]      i  = u[{DB + K - 1}:{DB}];
  wire [{DB - 1}:0]     d0 = u[{DB - 1}:0];
  wire [{D2 - 1}:0]     dt = d0[{DB - 1}:{D2S}];
  reg  [{B0 + B1 + B2 - 1}:0] t;
  always @(*) begin
    case (i)
{rows}
      default: t = {{{B0 + B1 + B2}{{1'b0}}}};
    endcase
  end
  wire [{2 * D2 - 1}:0] dd0 = dt * dt;
  wire [{B0 + B1 + B2 - 1}:0] tq;
  wire [{DB - 1}:0]     d;
  wire [{2 * D2 - 1}:0] dd;
  wire [XC-1:0] xd1;
  cip_pipe_reg #(.width({B0 + B1 + B2 + DB + 2 * D2} + XC), .depth(DD1), .stall_mode(1), .rst_mode(0)) u_rd1 (.clk(clk),
    .rst_n(1'b1), .en(en), .d({{t, d0, dd0, xc}}), .q({{tq, d, dd, xd1}}));
  // segment D2: the partial products of c1 d and c2 dt^2
  wire [{B0 - 1}:0] c0 = tq[{B0 + B1 + B2 - 1}:{B1 + B2}];
  wire [{B1 - 1}:0] c1 = tq[{B1 + B2 - 1}:{B2}];
  wire [{B2 - 1}:0] c2 = tq[{B2 - 1}:0];
  wire [{B1 + K1 - 1}:0]      q1l0 = c1 * d[{K1 - 1}:0];
  wire [{B1 + DB - K1 - 1}:0] q1h0 = c1 * d[{DB - 1}:{K1}];
  wire [{B2 + K2 - 1}:0]          q2l0 = c2 * dd[{K2 - 1}:0];
  wire [{B2 + 2 * D2 - K2 - 1}:0] q2h0 = c2 * dd[{2 * D2 - 1}:{K2}];
  wire [{B0 - 1}:0] c0q;
  wire [{B1 + K1 - 1}:0]      q1l;
  wire [{B1 + DB - K1 - 1}:0] q1h;
  wire [{B2 + K2 - 1}:0]          q2l;
  wire [{B2 + 2 * D2 - K2 - 1}:0] q2h;
  wire [XC-1:0] xd2;
  cip_pipe_reg #(.width({B0 + 2 * B1 + DB + 2 * B2 + 2 * D2} + XC), .depth(DD2), .stall_mode(1), .rst_mode(0)) u_rd2 (
    .clk(clk), .rst_n(1'b1), .en(en), .d({{c0, q1l0, q1h0, q2l0, q2h0, xd1}}), .q({{c0q, q1l, q1h, q2l, q2h, xd2}}));
  // segment D3: the products, aligned to g's fraction bits
  wire [{B1 + DB - 1}:0]     p1 = {{q1h, {K1}'b0}} + {{{DB - K1}'b0, q1l}};
  wire [{B2 + 2 * D2 - 1}:0] p2 = {{q2h, {K2}'b0}} + {{{2 * D2 - K2}'b0, q2l}};
  wire [{GF + 2}:0] a0 = {{{GF + 3 - (B0 - (C0F - GF))}'b0, c0q[{B0 - 1}:{C0F - GF}]}};
  wire [{GF + 2}:0] a1 = {{{GF + 3 - (B1 + DB - S1)}'b0, p1[{B1 + DB - 1}:{S1}]}};
  wire [{GF + 2}:0] a2 = {{{GF + 3 - (B2 + 2 * D2 - S2)}'b0, p2[{B2 + 2 * D2 - 1}:{S2}]}};
  wire [{GF + 2}:0] b0, b1, b2;
  wire [XC-1:0] xd;
  cip_pipe_reg #(.width({3 * (GF + 3)} + XC), .depth(DD3), .stall_mode(1), .rst_mode(0)) u_rd3 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({{a0, a1, a2, xd2}}), .q({{b0, b1, b2, xd}}));
  // segment E: g
  wire [{GF + 2}:0] g0 = b0 - b1 + b2;
  wire [{GF + 2}:0] g;
  wire [XC-1:0] xe;
  cip_pipe_reg #(.width({GF + 3} + XC), .depth(DE), .stall_mode(1), .rst_mode(0)) u_re (.clk(clk), .rst_n(1'b1), .en(en),
    .d({{g0, xd}}), .q({{g, xe}}));
  // segment F1: the partial products of wn g
  wire [{WN - 1}:0] wn  = xe[XC-1 -: {WN}];
  wire [{WN + KF - 1}:0]        vl0 = wn * g[{KF - 1}:0];
  wire [{WN + GF + 3 - KF - 1}:0] vh0 = wn * g[{GF + 2}:{KF}];
  wire [{WN + KF - 1}:0]        vl;
  wire [{WN + GF + 3 - KF - 1}:0] vh;
  wire [XC-1:0] xf;
  cip_pipe_reg #(.width({2 * WN + GF + 3} + XC), .depth(DF1), .stall_mode(1), .rst_mode(0)) u_rf1 (.clk(clk), .rst_n(1'b1),
    .en(en), .d({{vl0, vh0, xe}}), .q({{vl, vh, xf}}));
  // segment F2: the product, one bit of normalization
  wire [CL-1:0]     lzw = xf[CL:1];
  wire              wh  = xf[0];
  wire [{WN + GF + 2}:0] v = {{vh, {KF}'b0}} + {{{GF + 3 - KF}'b0, vl}};   // {WN + GF} fraction bits, in [1, pi)
  wire          tv = v[{WN + GF + 1}];
  wire [{MW - 1}:0]   mv = tv ? v[{WN + GF + 1}:{WN + GF + 2 - MW}] : v[{WN + GF}:{WN + GF + 1 - MW}];
  wire [{MW - 1}:0]   mn0 = wh ? {{1'b1, {MW - 1}'b0}} : mv;            // w = 1/2: sin(pi/2) = 1
  wire [CL-1:0] lz0 = wh ? {{CL{{1'b0}}}} : lzw - {{{{(CL-1){{1'b0}}}}, tv}};
  cip_pipe_reg #(.width({MW} + CL), .depth(DF2), .stall_mode(1), .rst_mode(0)) u_rf2 (.clk(clk), .rst_n(1'b1), .en(en),
    .d({{mn0, lz0}}), .q({{mn, lz}}));
endmodule
"""
    out = Path(__file__).resolve().parents[2] / "rtl" / "dw" / "cip_fx_sinpi.v"
    out.write_text(v)
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
