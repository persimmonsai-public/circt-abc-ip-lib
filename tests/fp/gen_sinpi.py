#!/usr/bin/env python3
"""Generate rtl/dw/cip_fx_sinpi.v: sin(pi w) for w in [0, 1/2) by a table and a degree-2 polynomial, the core of
DW_fp_sincos for sig_width <= 23 (doc/families/fp.md).

    python3 tests/fp/gen_sinpi.py            # rewrites rtl/dw/cip_fx_sinpi.v (and checks it)

Method. sin(pi w) = w * g(w), g(w) = sin(pi w) / w = sum_k (-1)^k pi^(2k+1) w^(2k) / (2k+1)!, a smooth function on
[2, pi]. Writing it as w * g keeps the relative accuracy of w for small w (no separate small-angle path). [0, 1/2) is cut
into 2^K segments of w, indexed by w's top bits directly (no square on the way to the table); on each, g(w0 + x) ~
c0 + c1 x + c2 x^2, the polynomial interpolating g at the three Chebyshev nodes of the segment. The datapath (all fixed
point, truncating):

    i  = w >> DB (the top K fraction bits below the 1/2 bit), d = w mod 2^DB     DB = WI - 1 - K
    d1 = d >> (DB - D1): the top D1 bits of d; dt = d >> (DB - D2): its top D2 bits
    S  = c0 2^(SF - C0F) + s1 c1 d1 2^(SF - C1F - FD1) + s2 c2 dt^2 2^(SF - C2F - 2 FD2)     one sum (one compressor
         tree), SF fraction bits; c1, c2 stored as magnitudes with the fixed signs s1, s2 of their segments
    g  = S >> (SF - GF)
    lzw = leading zeros of w, wn = top WN bits of w << lzw      (in parallel with the table and the sum)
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
import argparse
_ap = argparse.ArgumentParser()
for _n, _v in (("K", 7), ("D1", 21), ("D2", 13), ("SQ", 13), ("C0F", 27), ("C1F", 21), ("C2F", 11), ("GF", 28),
               ("WN", 28)):
    _ap.add_argument("--" + _n, type=int, default=_v)
_ap.add_argument("--MAXERR", type=float, default=0.2)
_ap.add_argument("--out", default=None)
_ap.add_argument("--dry", action="store_true")
_A = _ap.parse_args()
WI, K = 39, _A.K
D1, D2 = _A.D1, _A.D2               # bits of d in c1 d, of d squared
SQ = _A.SQ                          # low bits of dt^2 dropped
C0F, C1F, C2F = _A.C0F, _A.C1F, _A.C2F  # coefficient fraction bits
GF = _A.GF                          # fraction bits of g
MW = 28                             # mantissa bits handed to the rounding (P + 4)
WN = _A.WN                          # bits of the normalized w in the product
MAXERR = _A.MAXERR                  # ulp
KS, KF = 12, 15                     # split of d1 in c1 d1, of g in wn * g (pipelining only: exact)

DB = WI - 1 - K
FD1 = WI - (DB - D1)                # fraction bits of d1
FD2 = WI - (DB - D2)                # fraction bits of dt
SF = C1F + FD1
S2SH = SF - (C2F + 2 * FD2 - SQ)       # left shift of c2 dt^2 into the sum
assert S2SH >= 0 and SF >= C0F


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


def g_dec(w):
    s, term, k = Decimal(0), PI, 0
    pi2w2 = PI * PI * w * w
    while k < 30:
        s += term
        k += 1
        term = -term * pi2w2 / ((2 * k) * (2 * k + 1))
    return s


def coefficients():
    h = Decimal(1) / (1 << (K + 1))
    r3 = Decimal(3).sqrt()
    nodes = [h / 2 * (1 - r3 / 2), h / 2, h / 2 * (1 + r3 / 2)]        # Chebyshev nodes of [0, h]
    out = []
    for k in range(1 << K):
        w0 = k * h
        x0, x1, x2 = nodes
        y0, y1, y2 = (g_dec(w0 + x) for x in nodes)
        # Newton divided differences -> c0 + c1 x + c2 x^2
        f01 = (y1 - y0) / (x1 - x0)
        f12 = (y2 - y1) / (x2 - x1)
        f012 = (f12 - f01) / (x2 - x0)
        c2 = f012
        c1 = f01 - f012 * (x0 + x1)
        c0 = y0 - f01 * x0 + f012 * x0 * x1
        q = lambda v, f: int((v * (1 << f)).to_integral_value())          # round half even at 60 digits: ties never occur
        out.append((q(c0, C0F), q(c1, C1F), q(c2, C2F)))
    return out


TABS = coefficients()
S1 = -1 if all(c[1] <= 0 for c in TABS) else 1
S2 = -1 if all(c[2] <= 0 for c in TABS) else 1
assert all(c[1] * S1 >= 0 and c[2] * S2 >= 0 and c[0] > 0 for c in TABS), "coefficient signs differ between segments"
TAB = [(c0, abs(c1), abs(c2)) for c0, c1, c2 in TABS]
B0 = max(c[0] for c in TAB).bit_length()
B1 = max(c[1] for c in TAB).bit_length()
B2 = max(c[2] for c in TAB).bit_length()


def core(w):
    """the RTL datapath on one w (WI fraction bits); returns (mn, lz): sin(pi w) ~ mn 2^-(MW-1) 2^-lz"""
    if w >> (WI - 1):                                   # w = 1/2: exactly 1
        return 1 << (MW - 1), 0
    i, d = w >> DB, w & ((1 << DB) - 1)
    c0, c1, c2 = TAB[i]
    d1, dt = d >> (DB - D1), d >> (DB - D2)
    S = (c0 << (SF - C0F)) + S1 * c1 * d1 + S2 * ((c2 * ((dt * dt) >> SQ)) << S2SH)
    gv = S >> (SF - GF)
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
    for k in range(1, 1 << K):                      # segment edges of w and their neighbours
        e = k << DB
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
    if _A.dry:
        return
    rows = "\n".join(f"      {K}'d{i}: t = {{{B0}'d{c0}, {B1}'d{c1}, {B2}'d{c2}}};"
                     for i, (c0, c1, c2) in enumerate(TAB))
    BT = B0 + B1 + B2
    SW = SF + 3                         # the sum, modulo 2^SW (g < 4: no wrap of the result)
    GW = GF + 2                         # g in [2, pi)
    op1 = "-" if S1 < 0 else "+"
    op2 = "-" if S2 < 0 else "+"
    T2 = f"((c2 * dd) << {S2SH})" if S2SH else "c2 * dd"
    T2P = f"(p2 << {S2SH})" if S2SH else "p2"
    DDL = (f"  wire [{2 * D2 - 1}:0] ddf = dt * dt;\n  wire [{2 * D2 - SQ - 1}:0] dd0 = ddf[{2 * D2 - 1}:{SQ}];\n"
           if SQ else f"  wire [{2 * D2 - 1}:0] dd0 = dt * dt;\n")
    v = f"""// cip_fx_sinpi -- sin(pi w), w in [0, 1/2], by a table and a degree-2 polynomial (internal helper of
// DW_fp_sincos for sig_width <= 23).
// GENERATED by tests/fp/gen_sinpi.py; edit the generator, not this file.
//
// sin(pi w) = w * g(w), g(w) = sin(pi w) / w: on {1 << K} segments of w in [0, 1/2), indexed by w's top bits (no square
// on the way to the table), g = c0 {op1} c1 d {op2} c2 d^2 (interpolation at the segment's Chebyshev nodes; c1, c2 stored
// as magnitudes), the three terms summed as one expression. w is normalized (its leading-zero count lzw) in parallel
// with the table and the sum, so the product w * g needs one bit of normalization only.
// Out: mn ({MW} bits, leading 1) and lz with sin(pi w) ~ mn 2^-{MW - 1} 2^-lz; error below {MAXERR} ulp of a binary32 result
// (checked by the generator). w = 1/2 gives exactly 1: DW_fp_sincos reaches it for cos(pi a) with a tiny a, whose bits
// the reduction drops. w = 0 is out of range (the caller's exact case).
// WI >= {WI}: w may carry more fraction bits (the radian reduction's); the table and the polynomial use its top
// {1 + K + D1}.
// Pipelining (cip_fp_sincos): eight register depths, each a cip_pipe_reg chain (enabled by en, no reset): DC1 after the
// table, dt^2 and the count of w, DC2 after the products c1 d (two partial products) and c2 dt^2, DD1 after g, DD2
// after the partial products of wn g, DD3 after their sum and the normalization, then DE, DF1 and DF2 on the outputs. A
// product split into two partial products (one per half of an operand) and summed in the next segment is exact. With
// DC2 = 0 (DD2 = 0) the products are written unsplit. All 0: combinational.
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
  // segment C1: the table, dt^2, the normalized w
  wire [{K - 1}:0]  i  = w[WI-2 -: {K}];
  wire [{D1 - 1}:0] d10 = w[WI-{2 + K} -: {D1}];                       // d, 2^-{FD1}
  wire [{D2 - 1}:0] dt = w[WI-{2 + K} -: {D2}];                       // d, 2^-{FD2}
  reg  [{BT - 1}:0] t;
  always @(*) begin
    case (i)
{rows}
      default: t = {{{BT}{{1'b0}}}};
    endcase
  end
{DDL}  wire [CL-1:0] lzw0;
  cip_fp_lzc #(.W(WI), .CW(CL)) u_lzw (.a(w), .cnt(lzw0));
  wire [WI-1:0] wsh = w << lzw0;
  wire [{WN - 1}:0] wn0 = wsh[WI-1 -: {WN}];
  wire          wh0 = w[WI-1];                                  // w = 1/2
  wire [{BT - 1}:0] tq;
  wire [{D1 - 1}:0] d1;
  wire [{2 * D2 - SQ - 1}:0] dd;
  wire [XC-1:0] xc;
  cip_pipe_reg #(.width({BT + D1 + 2 * D2 - SQ} + XC), .depth(DC1), .stall_mode(1), .rst_mode(0)) u_rc1 (.clk(clk),
    .rst_n(1'b1), .en(en), .d({{t, d10, dd0, wn0, lzw0, wh0}}), .q({{tq, d1, dd, xc}}));
  wire [{B0 - 1}:0] c0 = tq[{BT - 1}:{B1 + B2}];
  wire [{B1 - 1}:0] c1 = tq[{B1 + B2 - 1}:{B2}];
  wire [{B2 - 1}:0] c2 = tq[{B2 - 1}:0];
  // segments C2 and D1: S = c0 {op1} c1 d {op2} c2 dt^2 at 2^-{SF}, g its top bits (2^-{GF})
  wire [{GW - 1}:0] g0;
  wire [XC-1:0] xd1;
  generate
    if (DC2 == 0) begin : g_s1
      wire [{SW - 1}:0] s = {{c0, {SF - C0F}'b0}} {op1} c1 * d1 {op2} {T2};
      assign g0 = s[{SF - GF + GW - 1}:{SF - GF}];
      assign xd1 = xc;
    end else begin : g_s2
      wire [{B1 + KS - 1}:0]      p1l0 = c1 * d1[{KS - 1}:0];
      wire [{B1 + D1 - KS - 1}:0] p1h0 = c1 * d1[{D1 - 1}:{KS}];
      wire [{B2 + 2 * D2 - SQ - 1}:0]  p20  = c2 * dd;
      wire [{B0 - 1}:0]           c0q;
      wire [{B1 + KS - 1}:0]      p1l;
      wire [{B1 + D1 - KS - 1}:0] p1h;
      wire [{B2 + 2 * D2 - SQ - 1}:0]  p2;
      cip_pipe_reg #(.width({B0 + 2 * B1 + D1 + B2 + 2 * D2 - SQ} + XC), .depth(DC2), .stall_mode(1), .rst_mode(0)) u_rc2 (
        .clk(clk), .rst_n(1'b1), .en(en), .d({{c0, p1l0, p1h0, p20, xc}}), .q({{c0q, p1l, p1h, p2, xd1}}));
      wire [{SW - 1}:0] s = {{c0q, {SF - C0F}'b0}} {op1} {{p1h, {KS}'b0}} {op1} p1l {op2} {T2P};
      assign g0 = s[{SF - GF + GW - 1}:{SF - GF}];
    end
  endgenerate
  wire [{GW - 1}:0] g;
  wire [XC-1:0] xe;
  cip_pipe_reg #(.width({GW} + XC), .depth(DD1), .stall_mode(1), .rst_mode(0)) u_rd1 (.clk(clk), .rst_n(1'b1), .en(en),
    .d({{g0, xd1}}), .q({{g, xe}}));
  // segments D2 and D3: v = wn g, one bit of normalization
  wire [{WN - 1}:0] wn = xe[XC-1 -: {WN}];
  wire [{WN + GW - 1}:0] v;
  wire [XC-1:0] xf;
  generate
    if (DD2 == 0) begin : g_v1
      assign v = wn * g;
      assign xf = xe;
    end else begin : g_v2
      wire [{WN + KF - 1}:0]      vl0 = wn * g[{KF - 1}:0];
      wire [{WN + GW - KF - 1}:0] vh0 = wn * g[{GW - 1}:{KF}];
      wire [{WN + KF - 1}:0]      vl;
      wire [{WN + GW - KF - 1}:0] vh;
      cip_pipe_reg #(.width({2 * WN + GW} + XC), .depth(DD2), .stall_mode(1), .rst_mode(0)) u_rd2 (.clk(clk),
        .rst_n(1'b1), .en(en), .d({{vl0, vh0, xe}}), .q({{vl, vh, xf}}));
      assign v = {{vh, {KF}'b0}} + {{{GW - KF}'b0, vl}};
    end
  endgenerate
  wire [CL-1:0]     lzw = xf[CL:1];
  wire              wh  = xf[0];
  wire          tv = v[{WN + GF + 1}];                          // {WN + GF} fraction bits, in [1, pi)
  wire [{MW - 1}:0]   mv = tv ? v[{WN + GF + 1}:{WN + GF + 2 - MW}] : v[{WN + GF}:{WN + GF + 1 - MW}];
  wire [{MW - 1}:0]   mn0 = wh ? {{1'b1, {MW - 1}'b0}} : mv;            // w = 1/2: sin(pi/2) = 1
  wire [CL-1:0] lz0 = wh ? {{CL{{1'b0}}}} : lzw - {{{{(CL-1){{1'b0}}}}, tv}};
  cip_pipe_reg #(.width({MW} + CL), .depth(DD3 + DE + DF1 + DF2), .stall_mode(1), .rst_mode(0)) u_rf (.clk(clk),
    .rst_n(1'b1), .en(en), .d({{mn0, lz0}}), .q({{mn, lz}}));
endmodule
"""
    out = Path(_A.out) if _A.out else Path(__file__).resolve().parents[2] / "rtl" / "dw" / "cip_fx_sinpi.v"
    out.write_text(v)
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
