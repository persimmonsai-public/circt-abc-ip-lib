#!/usr/bin/env python3
"""Write the binary32 table + quadratic core of rtl/dw/cip_fp_exp2c.v (between its "generated quadratic" markers).

    python3 tests/fp/gen_exp2q.py            # rewrites the block (and checks it)

cip_fp_exp2c computes 2^f for the fraction f of its fixed-point input (Q fraction bits). For binary32 (sig_width = 23,
Q = 36) it uses, in place of the shift-and-add rows, a 2^K-entry table and a quadratic:

    h = f >> RB (the top K bits), r = f mod 2^RB (r 2^-Q < 2^-K)
    r1 = the top R1 bits of r;  rt = the top RT bits of r;  rq = rt^2 >> SQ
    s  = c0 2^(F - C0F) + (c1 r1) 2^S1 + (c2 rq) 2^S2 + 2^(F - Q - 1)     one sum (F fraction bits): one compressor tree
    y  = s >> (F - Q)                                                       2^f with Q fraction bits

c0 + c1 x + c2 x^2 interpolates 2^(h 2^-K + x) at the three Chebyshev nodes of the segment; segment 0 at x = 0, h/2 and
0.933 h instead, so that 2^0 = 1 exactly (c0 = 1: an integer input of DW_fp_exp2 gives an exact result). The operand
truncations (r1, rt, rq) only ever lower the sum; their mean loss over the segment is added to c0 (not in segment 0,
whose c0 stays exactly 1). Coefficients are rounded to nearest at their widths; c1 and c2 are positive.

Error budget: DW_fp_exp / DW_fp_exp2 round y to nearest with a sticky bit, so any |y - 2^f| below half an ulp
(2^-24 of y in [1, 2)) keeps the result faithful. The widths below are chosen for |y - 2^f| < 2^-MAXLOG with MAXLOG
= 27, a quarter of that budget and below the 1/8 ulp (2^-26) of the library's shift-and-add rows, which every other
format still uses.

Arithmetic: Python's decimal module at 60 significant digits. Check: the integer datapath is evaluated at the segment
edges (and their neighbours, the middles), both ends, 64 points per segment and 40000 random f; |y - 2^f| must stay
below 2^-MAXLOG. The script refuses to write the block otherwise.
"""
import argparse
import random
import re
from decimal import Decimal, getcontext
from pathlib import Path

getcontext().prec = 60

Q = 36
ap = argparse.ArgumentParser()
ap.add_argument("--K", type=int, default=7)          # table index bits
ap.add_argument("--c0f", type=int, default=30)      # coefficient fraction bits
ap.add_argument("--c1f", type=int, default=23)
ap.add_argument("--c2f", type=int, default=16)
ap.add_argument("--r1", type=int, default=23)       # bits of r into the c1 product
ap.add_argument("--rt", type=int, default=15)       # bits of r squared
ap.add_argument("--rq", type=int, default=16)       # bits of r^2 kept (from the top of the square)
ap.add_argument("--maxlog", type=float, default=27.0)
ap.add_argument("--lib", default=str(Path(__file__).resolve().parents[2]))
ap.add_argument("--dry", action="store_true")
A = ap.parse_args()
K, C0F, C1F, C2F, R1, RT, RQ, MAXLOG = A.K, A.c0f, A.c1f, A.c2f, A.r1, A.rt, A.rq, A.maxlog
RB = Q - K                          # bits of r
SQ = 2 * RT - RQ                    # low bits of the square dropped
P1 = C1F + K + R1                   # fraction bits of c1 r1
P2 = C2F + 2 * (K + RT) - SQ        # fraction bits of c2 rq
F = max(C0F, P1, P2, Q + 1)         # fraction bits of the sum
assert R1 <= RB and RT <= RB and 0 <= SQ < 2 * RT

LN2 = Decimal(2).ln()
ONE = Decimal(1)


def exp2(x):
    return (x * LN2).exp()


def poly():
    h = ONE / (1 << K)
    r3 = Decimal(3).sqrt()
    cheb = [h / 2 * (1 - r3 / 2), h / 2, h / 2 * (1 + r3 / 2)]          # Chebyshev nodes of [0, h]
    out = []
    for k in range(1 << K):
        x0, x1, x2 = [Decimal(0), h / 2, h * Decimal("0.933")] if k == 0 else cheb
        y0, y1, y2 = (exp2(k * h + x) for x in (x0, x1, x2))
        f01 = (y1 - y0) / (x1 - x0)
        f12 = (y2 - y1) / (x2 - x1)
        f012 = (f12 - f01) / (x2 - x0)
        c2 = f012
        c1 = f01 - f012 * (x0 + x1)
        c0 = y0 - f01 * x0 + f012 * x0 * x1
        out.append((c0, c1, c2))
    return out


def q(v, fb):
    return int((v * (1 << fb)).to_integral_value())


def trunc_loss(c1, c2):
    """mean of (c1 r + c2 r^2) - (c1 r1 + c2 rq) over r uniform in [0, 2^-K), as a value"""
    d1 = Decimal(1) / (1 << (K + R1)) / 2                 # mean truncation of r1
    dt = Decimal(1) / (1 << (K + RT)) / 2                 # mean truncation of rt
    rm = Decimal(1) / (1 << K) / 2                         # mean r
    # r^2 - rt^2 ~ 2 r dt; rq drops the low SQ bits of rt^2 (mean half of 2^SQ LSBs of the square)
    dsq = 2 * rm * dt + (Decimal((1 << SQ) - 1) / 2 if SQ else 0) / (Decimal(1) * (1 << (2 * (K + RT))))
    return c1 * d1 + c2 * dsq


P = poly()
TAB = []
for k, (c0, c1, c2) in enumerate(P):
    q1, q2 = q(c1, C1F), q(c2, C2F)
    q0 = (1 << C0F) if k == 0 else q(c0 + trunc_loss(Decimal(q1) / (1 << C1F), Decimal(q2) / (1 << C2F)), C0F)
    TAB.append((q0, q1, q2))
assert TAB[0][0] == 1 << C0F and all(c[1] > 0 and c[2] > 0 for c in TAB)
B = [max(c[p] for c in TAB).bit_length() for p in range(3)]


def core(f):
    h, r = f >> RB, f & ((1 << RB) - 1)
    c0, c1, c2 = TAB[h]
    r1 = r >> (RB - R1)
    rt = r >> (RB - RT)
    rq = (rt * rt) >> SQ
    s = (c0 << (F - C0F)) + ((c1 * r1) << (F - P1)) + ((c2 * rq) << (F - P2)) + (1 << (F - Q - 1))
    return s >> (F - Q)


def check():
    rnd = random.Random(1)
    one, seg = 1 << Q, 1 << RB
    fs = {0, 1, one - 1} | {rnd.randrange(one) for _ in range(40000)}
    fs |= {k * seg + d for k in range(1 << K) for d in (0, 1, seg // 2, seg - 1)}
    fs |= {k * seg + (seg * i) // 64 + rnd.randrange(seg // 64) for k in range(1 << K) for i in range(64)}
    worst = Decimal(0)
    for f in fs:
        worst = max(worst, abs(Decimal(core(f)) / one - exp2(Decimal(f) / one)))
    assert core(0) == one
    return float(worst.ln() / LN2)


def main():
    lg = check()
    pp = B[1] * R1 + RT * (RT + 1) // 2 + B[2] * RQ
    print(f"cip_fp_exp2c quadratic: {1 << K} entries x ({B[0]} + {B[1]} + {B[2]}) = {B[0] + B[1] + B[2]} bits; "
          f"products {B[1]}x{R1} + {B[2]}x{RQ} + square {RT} (~{pp} partial-product bits), sum F={F}; "
          f"max |y - 2^f| = 2^{lg:.2f} (limit 2^-{MAXLOG})")
    if lg >= -MAXLOG:
        raise SystemExit("error above the limit: not written")
    if A.dry:
        return
    fns = []
    for p in range(3):
        rows = "\n".join(f"          {K}'d{i}: q{p} = {B[p]}'d{c[p]};" for i, c in enumerate(TAB))
        fns.append(f"""      function automatic [{B[p] - 1}:0] q{p}(input [{K - 1}:0] h);
        case (h)
{rows}
          default: q{p} = {B[p]}'d0;
        endcase
      endfunction""")
    fn = "\n".join(fns)

    def sh(e, n):
        return f"({e} << {n})" if n else e
    blk = f"""    if (sig_width == 23 && Q == 36) begin : g_quad
      // ---- generated quadratic (tests/fp/gen_exp2q.py; do not edit by hand)
{fn}
      wire [{K - 1}:0]  h  = f[{Q - 1}:{RB}];
      wire [{RB - 1}:0] r  = f[{RB - 1}:0];                        // r * 2^-{Q}, r < 2^-{K}
      wire [{R1 - 1}:0] r1 = r[{RB - 1}:{RB - R1}];                        // r truncated, 2^-{K + R1}
      wire [{RT - 1}:0] rt = r[{RB - 1}:{RB - RT}];                        // r truncated, 2^-{K + RT}
      wire [{2 * RT - 1}:0] rr = rt * rt;
      wire [{RQ - 1}:0] rq = rr[{2 * RT - 1}:{SQ}];                       // r^2, 2^-{2 * (K + RT) - SQ}
      wire [{F}:0] p1 = q1(h) * r1;
      wire [{F}:0] p2 = q2(h) * rq;
      // c0 + c1 r + c2 r^2 at 2^-{F} as one sum (one compressor tree), rounded to 2^-{Q}
      wire [{F}:0] s = {{q0(h), {F - C0F}'b0}} + {sh('p1', F - P1)} + {sh('p2', F - P2)} + ({F + 1}'d1 << {F - Q - 1});
      assign yn = {{1'b0, s[{F}:{F - Q}]}};
      // ---- end of the generated quadratic
"""
    if F - C0F == 0:
        blk = blk.replace(f"{{q0(h), 0'b0}}", "q0(h)")
    path = Path(A.lib) / "rtl" / "dw" / "cip_fp_exp2c.v"
    text = path.read_text()
    new, n = re.subn(r"    if \(sig_width == 23 && Q == 36\) begin : g_quad\n.*?      // ---- end of the generated quadratic\n",
                     lambda m: blk, text, flags=re.S)
    if n != 1:
        raise SystemExit("markers not found")
    path.write_text(new)
    print(f"wrote {path}")


if __name__ == "__main__":
    main()
