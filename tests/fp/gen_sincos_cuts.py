#!/usr/bin/env python3
"""Write the pipeline cut table of rtl/dw/cip_fp_sincos.v (between its "generated cut table" markers).

    python3 tests/fp/gen_sincos_cuts.py

cip_fp_sincos has 13 candidate cut points (A, B, C1, C2, D1, D2, D3, E, F1, F2, G, H1, H: its header) and so 14
segments.
For stages = S it places S - 1 register ranks: for S - 1 <= 13, at the S - 1 distinct cuts that minimize the largest
segment sum (the stage delay), from the segment weights below; beyond 13, the extra ranks go after the rounding (cut H),
where they only add latency. The partition is exact (dynamic programming over the contiguous segments). The weights are
relative segment delays (only their ratios matter) from a characterization build with one register at every cut
(binary32, pi_multiple = 1): POLY for the table + polynomial core (sig_width <= 23), CORDIC for the
CORDIC core (its eight core cuts after every eighth of its iterations, one weight each).
"""
import re
from pathlib import Path

NAMES = ["A", "B", "C1", "C2", "D1", "D2", "D3", "E", "F1", "F2", "G", "H1", "H"]
POLY = [6, 5, 10, 9, 6, 8, 2, 9, 9, 3, 3, 6, 4, 2]      # segments: before A, A-B, ..., after H (measured; the small
                                                         # path sets C1-C2 and C2-D1)
CORDIC = [8, 8, 40, 40, 40, 40, 40, 40, 40, 40, 2, 6, 5, 1]
SMAX = 16
BITS = 4                                                   # depth per cut in the table (up to 15)


def partition(w, r):
    """the r cut indices (cut i after segment i) minimizing the largest stage"""
    n = len(w)
    pre = [0]
    for x in w:
        pre.append(pre[-1] + x)
    seg = lambda i, j: pre[j] - pre[i]                     # segments i..j-1
    INF = float("inf")
    # best[k][j]: the smallest max over segments 0..j-1 cut into k+1 stages, the last ending at j
    best = [[INF] * (n + 1) for _ in range(r + 1)]
    arg = [[-1] * (n + 1) for _ in range(r + 1)]
    for j in range(1, n + 1):
        best[0][j] = seg(0, j)
    for k in range(1, r + 1):
        for j in range(k + 1, n + 1):
            for i in range(k, j):
                v = max(best[k - 1][i], seg(i, j))
                if v < best[k][j]:
                    best[k][j], arg[k][j] = v, i
    cuts, j = [], n
    for k in range(r, 0, -1):
        i = arg[k][j]
        cuts.append(i - 1)                                 # a stage boundary before segment i is cut i - 1
        j = i
    return sorted(cuts), best[r][n]


def table(w):
    rows, report = [], []
    for s in range(1, SMAX + 1):
        r = min(s - 1, len(NAMES))
        cuts, worst = partition(w, r) if r else ([], sum(w))
        depth = [0] * len(NAMES)
        for c in cuts:
            depth[c] += 1
        depth[NAMES.index("H")] += (s - 1) - r            # beyond 12 ranks: after the rounding
        rows.append(depth)
        report.append(f"  S={s:2d}: longest stage {worst / 10:.1f} ns  cuts {' '.join(NAMES[c] for c in cuts)}")
    return rows, report


def verilog(name, rows):
    # TBL[((S - 1) * 13 + i) * 4 +: 4] = the depth at cut i for stages S; written high row first
    flat = []
    for depth in reversed(rows):
        for d in reversed(depth):
            flat.append(f"{BITS}'d{d}")
    lines = []
    per = 13
    for k in range(0, len(flat), per):
        lines.append("    " + ", ".join(flat[k:k + per]))
    return (f"  localparam [{SMAX * len(NAMES) * BITS}-1:0] {name} = {{\n" + ",\n".join(lines) + "};")


def main():
    pr, prep = table(POLY)
    cr, crep = table(CORDIC)
    print("POLY (sig_width <= 23):\n" + "\n".join(prep))
    print("CORDIC:\n" + "\n".join(crep))
    block = ("  // ---- generated cut table (tests/fp/gen_sincos_cuts.py; do not edit by hand)\n"
             f"  localparam integer SMAX = {SMAX};\n"
             + verilog("TPOLY", pr) + "\n" + verilog("TCORD", cr) + "\n"
             "  // ---- end of the generated cut table\n")
    f = Path(__file__).resolve().parents[2] / "rtl" / "dw" / "cip_fp_sincos.v"
    t = f.read_text()
    t2, n = re.subn(r"  // ---- generated cut table.*?  // ---- end of the generated cut table\n", lambda m: block, t,
                    flags=re.S)
    if n != 1:
        raise SystemExit(f"{f}: no generated cut table markers")
    f.write_text(t2)
    print(f"wrote the cut table into {f}")


if __name__ == "__main__":
    main()
