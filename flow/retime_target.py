#!/usr/bin/env python3
"""Retime a block for a clock period, with STA feedback.

    retime_target.py --top T [-G k=v ...] --lib asap7|gt3 --clock CLK
                     --period PS [--iters 4] --out DIR files...

syn.retime.mode=target retimes for a period through the pass's level model
(AIG levels x a per-level delay derived from the library, LEVEL_FACTOR).
Mapping and sizing move the real delay off that estimate, so this loop
times each result with OpenSTA (sta_ip.py, I/O delays = flop clock-to-Q /
setup) and, while the block misses the period, retimes again for a tighter
target: target -= miss (the period the pass aims at shrinks by what STA saw
over). It stops when the block meets the period, when the target stops
changing the netlist, or after --iters. Writes <out>/target.json.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from run_ip import resolve_lib, synthesize  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--top", required=True)
    ap.add_argument("-G", action="append", default=[])
    ap.add_argument("--lib", required=True)
    ap.add_argument("--clock", required=True)
    ap.add_argument("--period", type=float, required=True)
    ap.add_argument("--iters", type=int, default=4)
    ap.add_argument("--out", type=Path, required=True)
    a = ap.parse_args()
    params = dict(g.split("=", 1) for g in a.G)
    params = {k: int(v) if v.lstrip("-").isdigit() else v for k, v in params.items()}
    files = [f.resolve() for f in a.files]
    out = a.out.resolve()
    hist = []
    target = a.period
    last_regs = None
    for i in range(a.iters):
        s = synthesize(a.top, files, params, resolve_lib(a.lib), out / f"it{i}", int(a.period),
                       options={"syn.retime.enable": True, "syn.retime.mode": "target",
                                "syn.retime.target_ps": round(target, 1)},
                       sta_clock=a.clock)
        mp = s["timing"]["min_period_ps"]
        regs = s["flops"]
        hist.append({"iter": i, "target_ps": round(target, 1), "min_period_ps": mp,
                     "flops": regs, "area": round(s["area"], 3)})
        print(f"[target] it{i}: target {target:.0f} ps -> STA {mp:.0f} ps, {regs} flops",
              flush=True)
        if mp <= a.period or (last_regs is not None and regs == last_regs and i > 0
                              and hist[-2]["min_period_ps"] == mp):
            break
        last_regs = regs
        target -= mp - a.period
        if target <= 0:
            break
    res = {"top": a.top, "params": params, "lib": a.lib, "period_ps": a.period,
           "met": hist[-1]["min_period_ps"] <= a.period, "iterations": hist}
    (out / "target.json").write_text(json.dumps(res, indent=1) + "\n")
    print(json.dumps(res))


if __name__ == "__main__":
    main()
