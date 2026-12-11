#!/usr/bin/env python3
"""Write the binary32 table + polynomial core of rtl/dw/DW_fp_invsqrt.v (between its "generated table" markers).

    python3 tests/fp/gen_invsqrt.py            # rewrites the block (and checks it exhaustively)
    python3 tests/fp/gen_invsqrt.py --check    # only checks the block that is in the file

DW_fp_invsqrt needs G = floor(u), u = 2^25 / sqrt(x), x = 2^j m in [1, 4) (m = mn 2^-23 the normalized significand,
j = 1 when the exponent is odd). For binary32 (sig_width = 23) it computes a candidate c with |c - u| < 1 from a table
and a polynomial, and decides G = c or c - 1 exactly (in the RTL, from the low DB bits of c^2 mn; see its header).

Candidate (the RTL evaluates exactly this integer arithmetic):

    i  = {j, top K bits of m's fraction}            2^(K+1) segments, x in [1, 2) and [2, 4)
    dx = the low L = 23 - K fraction bits            (unsigned)
    pq = (dx >> T2)^2 >> S2                          truncated square
    s  = c0 2^E0 - c1 dx + c2 pq + 2^(W-1)          one sum (W fraction bits): one compressor tree
    c  = s >> W                                      u rounded to an integer (|c - u| < 1 is what is required)

Coefficients: per segment, least squares on every dx of the segment with the truncated square as the basis function
(c2 quantized first, then c1 refitted and quantized, then c0 centred between the extreme errors and quantized), all in
float64 (u < 2^25, s < 2^45: the fit error is far below the W-th fraction bit).

Check (exhaustive, every j and every m: 2^24 cases): floor(u) in {c - 1, c}, and the RTL's exact decision gives
G = floor(u). u is evaluated in long double (64-bit significand); the few cases where u is too close to an integer to
classify that way are decided with Python integers. The script refuses to write the block if any case fails.
"""
import re
import sys
from pathlib import Path

import numpy as np

K, W, E0, T2, S2 = 7, 18, 15, 4, 9      # segments 2 x 2^K; sum fraction bits; c0 shift; square truncation
TR1, TR2 = 13, 13  # product columns below 2^TR (sum LSBs) left out of c1 dx / c2 pq
TT = 20                                 # columns below 2^TT left out of the exact test's product
DB = 50                                 # the exact test's residual bits (needs |d| < 2^(DB-1) for every input)
L = 23 - K
RTL = Path(__file__).resolve().parents[2] / "rtl/dw/DW_fp_invsqrt.v"
BEGIN = "      // ---- generated table (tests/fp/gen_invsqrt.py; do not edit by hand)"
END = "      // ---- end of the generated table"


def fit():
    n = 1 << L
    dx = np.arange(n, dtype=np.int64)
    p2 = ((dx >> T2) * (dx >> T2)) >> S2
    cs = [[], [], []]
    for j in range(2):
        for h in range(1 << K):
            m = (h << L) + dx
            t = (2.0 ** 25 / np.sqrt((1.0 + m / 2.0 ** 23) * 2.0 ** j)) * 2.0 ** W
            B = np.stack([np.ones(n), -dx.astype(np.float64), p2.astype(np.float64)], axis=1)
            sc = np.array([1.0, float(n), float(p2.max())])
            sol = np.linalg.lstsq(B / sc, t, rcond=None)[0] / sc
            c2 = int(round(sol[2]))
            r = t - c2 * B[:, 2]
            sol = np.linalg.lstsq(B[:, :2] / sc[:2], r, rcond=None)[0] / sc[:2]
            c1 = int(round(sol[1]))
            r = t - tprod(c2, p2, 2 * (L - T2) - S2, TR2) + tprod(c1, dx, L, TR1)
            c0 = int(round((r.max() + r.min()) / 2 / 2.0 ** E0))
            for v, c in zip(cs, (c0, c1, c2)):
                v.append(c)
    return cs


def tprod(c, b, nb, tr):
    """c * b (b of nb bits) without the partial-product bits of weight below 2^tr (the RTL's truncated product)."""
    if tr == 0:
        return c * b
    acc = np.zeros(np.broadcast(c, b).shape, dtype=np.int64)
    for k in range(nb):
        acc += ((b >> k) & 1) * ((c << k) & ~((1 << tr) - 1))
    return acc


def widths(cs):
    return [max(max(v).bit_length(), 1) for v in cs]


def candidate(cs, j, m):
    """The RTL's integer candidate c for arrays m (one j)."""
    h = (m >> L) + (j << K)
    dx = m & ((1 << L) - 1)
    p2 = ((dx >> T2) * (dx >> T2)) >> S2
    c0, c1, c2 = (np.array(v, dtype=np.int64)[h] for v in cs)
    s = (c0 << E0) - tprod(c1, dx, L, TR1) + tprod(c2, p2, 2 * (L - T2) - S2, TR2) + (1 << (W - 1))
    return s >> W


def check(cs):
    bad = 0
    emax = 0.0
    for j in range(2):
        m = np.arange(1 << 23, dtype=np.int64)
        c = candidate(cs, j, m)
        u = np.longdouble(2.0 ** 25) / np.sqrt((np.longdouble(1) + m.astype(np.longdouble) / np.longdouble(2.0 ** 23))
                                                * np.longdouble(2.0 ** j))
        e = (c.astype(np.longdouble) - u)
        emax = max(emax, float(np.abs(e).max()))
        fl = np.floor(u).astype(np.int64)
        near = np.abs(u - np.round(u)) < np.longdouble(2.0 ** -20)
        for k in np.nonzero(near)[0]:                     # exact floor for the few u close to an integer
            mn = (1 << 23) | int(m[k])
            lo, hi = int(fl[k]) - 1, int(fl[k]) + 2
            fl[k] = max(g for g in range(lo, hi) if g * g * (mn << j) <= 1 << 73)
        okc = (fl == c) | (fl == c - 1)
        okc &= (c >= 1 << 24) & (c <= 1 << 25)            # the RTL squares {1, c[23:0]} unless c = 2^25
        # the RTL's decision: w = c^2 mn mod 2^DB without the partial-product bits below 2^TT (c < 2^25; the square
        # is of {1, c[23:0]}); c > u <=> w[DB-1] = 0. c = 2^25: c > u unless exact.
        mn = (1 << 23) | m
        cl = (1 << 24) | (c & ((1 << 24) - 1))
        c2 = cl * cl
        MD = (1 << DB) - 1
        w = np.zeros_like(c2)
        for k in range(24):
            row = ((c2 & ((1 << (DB - k)) - 1)) << k) & MD & ~((1 << TT) - 1)
            w = (w + ((mn >> k) & 1) * row) & MD
        exact = (m == 0) & (j == 0)
        pos = np.where(c >= 1 << 25, ~exact, (((w >> (DB - 1)) & 1) == 0) & ~exact)
        G = c - pos.astype(np.int64)
        okg = G == fl
        nb = int((~(okc & okg)).sum())
        if nb:
            k = int(np.nonzero(~(okc & okg))[0][0])
            print(f"j {j}: {nb} failures, first m {k:06x} c {c[k]} floor {fl[k]}")
        bad += nb
    print(f"checked 2^24 cases: max |c - u| = {emax:.4f}, failures {bad}")
    return bad == 0


def prod(c, wc, b, nb, tr, sw):
    """Verilog for c * b, or for its partial-product rows without the bits of weight below 2^tr."""
    if tr == 0:
        return f"{c} * {b}"
    rows = []
    mask = ((1 << sw) - 1) & ~((1 << tr) - 1)
    for k in range(nb):
        if k + wc <= tr:
            continue
        rows.append(f"({{{sw}{{{b}[{k}]}}}} & ({{{sw - wc}'d0, {c}}} << {k}) & {sw}'h{mask:x})")
    return "(" + "\n          + ".join(rows) + ")"


def block(cs):
    w0, w1, w2 = widths(cs)
    n = 1 << (K + 1)
    out = [BEGIN]
    for k, (v, wd) in enumerate(zip(cs, (w0, w1, w2))):
        out.append(f"      function automatic [{wd - 1}:0] tc{k}(input [{K}:0] h);")
        out.append("        case (h)")
        for i in range(n):
            out.append(f"          {K + 1}'d{i}: tc{k} = {wd}'d{v[i]};")
        out.append(f"          default: tc{k} = {wd}'d0;")
        out.append("        endcase")
        out.append("      endfunction")
    sw = 25 + W + 2
    a = L - T2
    pw = 2 * a - S2
    out += [
        f"      wire [{K}:0]  h  = {{odd, mn[22:{L}]}};",
        f"      wire [{L - 1}:0] dx = mn[{L - 1}:0];",
        f"      wire [{2 * a - 1}:0] dq = dx[{L - 1}:{T2}] * dx[{L - 1}:{T2}];",
        f"      wire [{pw - 1}:0] pq = dq[{2 * a - 1}:{S2}];",
        f"      // c0 2^{E0} - c1 dx + c2 pq + 2^{W - 1} as one sum (one compressor tree), fraction bits {W}; c = round(u)",
        f"      wire [{w0 - 1}:0] k0 = tc0(h);",
        f"      wire [{w1 - 1}:0] k1 = tc1(h);",
        f"      wire [{w2 - 1}:0] k2 = tc2(h);",
        f"      wire [{sw - 1}:0] s = {{k0, {E0}'b0}} - {prod('k1', w1, 'dx', L, TR1, sw)} + "
        f"{prod('k2', w2, 'pq', pw, TR2, sw)} + {sw}'d{1 << (W - 1)};",
        f"      assign c = s[{W + 25}:{W}];",
        f"      localparam integer TT = {TT};                  // exact test: product columns below 2^TT left out",
        f"      localparam integer DB = {DB};                  // exact test: residual bits",
        END,
    ]
    return "\n".join(out)


def main():
    text = RTL.read_text()
    i, k = text.find(BEGIN), text.find(END)
    if i < 0 or k < 0:
        sys.exit(f"{RTL}: generated-table markers not found")
    cs = fit()
    print("coefficient widths", widths(cs))
    if "--check" in sys.argv:
        cur = text[i:k + len(END)]
        if cur != block(cs):
            sys.exit("the block in the RTL differs from the generated one")
        sys.exit(0 if check(cs) else 1)
    if not check(cs):
        sys.exit("check failed: block not written")
    RTL.write_text(text[:i] + block(cs) + text[k + len(END):])
    print(f"wrote {RTL}")


if __name__ == "__main__":
    main()
