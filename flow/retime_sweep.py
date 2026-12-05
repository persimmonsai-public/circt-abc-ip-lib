#!/usr/bin/env python3
"""Retiming results on the pipelined blocks (circt-abc syn.retime.*).

    retime_sweep.py [--lib asap7 gt3] [--blocks NAME ...] [--verify] [-j N]
                    [--out results-retime]

For every pipelined block of the manifest (its non-sim-only configs, plus
the 16x16 DW02_mult_k_stage) and every library: synthesize with retiming
off and on (syn.retime.mode=min_period), time both with OpenSTA
(flow/sta_ip.py) and record flops, area, min period. --verify adds
syn.retime.verify to the "on" runs (bmc + k-induction with witness ports;
clock gating is off in this flow anyway). Writes <out>/summary.{json,md}
and keeps each run's directory under <out>/runs/.

Public libraries only (asap7, gt3: the tech packs; nangate45, sky130hd).
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import manifest  # noqa: E402
from run_ip import resolve_lib, synthesize  # noqa: E402

BLOCKS = ["DW02_mult_2_stage", "DW02_mult_3_stage", "DW02_mult_4_stage",
          "DW02_mult_5_stage", "DW02_mult_6_stage", "CW_mult_n_stage", "DW_mult_pipe",
          "DW_div_pipe", "DW_sqrt_pipe", "DW_prod_sum_pipe", "DW_lp_piped_mult",
          "DW_lp_piped_fp_add", "DW_piped_mac", "DW_pl_reg", "DW_fir"]
EXTRA = {f"DW02_mult_{k}_stage": [{"A_width": 16, "B_width": 16}] for k in (2, 3, 4, 5, 6)}
PERIOD_PS = 1000


def cases(blocks):
    for ip in blocks:
        try:
            e = manifest.entry(ip)
        except Exception:
            print(f"[sweep] {ip}: not in the manifest, skipped", file=sys.stderr)
            continue
        cfgs = [c for c in e.get("configs", []) if not manifest.is_sim_only(ip, c)]
        cfgs += EXTRA.get(ip, [])
        for c in cfgs:
            yield ip, c, e


def tag(ip, params):
    return ip + "".join(f"_{k}{v}" for k, v in params.items())


def one(ip, params, e, lib, retime, verify, out):
    clock = e.get("clock")
    resets = manifest.resets(e)
    opts = {}
    if retime:
        opts = {"syn.retime.enable": True, "syn.retime.mode": "min_period"}
        if verify:
            opts["syn.retime.verify"] = True
            if clock:
                opts["syn.retime.verify_clock"] = clock
            if resets:
                opts["syn.retime.verify_resets"] = ",".join(
                    f"{r}={0 if r.endswith('_n') else 1}" for r in resets)
    d = out / "runs" / lib / tag(ip, params) / ("on" if retime else "off")
    t0 = time.time()
    try:
        s = synthesize(ip, [p.resolve() for p in manifest.rtl_files(ip)], params,
                       resolve_lib(lib), d, PERIOD_PS, options=opts,
                       sta_clock=clock or "-")
        r = {"ok": True, "flops": s["flops"], "area": round(s["area"], 3),
             "cells": s["cells"], "min_period_ps": s["timing"]["min_period_ps"],
             "critical_path": s["timing"].get("critical_path")}
        if retime and s.get("retime"):
            r["classes"] = [c for m in s["retime"] for c in m["classes"]]
        vj = d / "retime_verify" / "verdict.json"
        if vj.exists():
            r["verify"] = json.loads(vj.read_text())
    except Exception as ex:  # a failing run is a result too
        r = {"ok": False, "error": str(ex)[-800:]}
        vj = d / "retime_verify" / "verdict.json"
        if vj.exists():
            r["verify"] = json.loads(vj.read_text())
    r["seconds"] = round(time.time() - t0, 1)
    return r


def job(args):
    ip, params, e, lib, verify, out = args
    return (ip, params, lib, one(ip, params, e, lib, False, False, out),
            one(ip, params, e, lib, True, verify, out))


def table(rows) -> str:
    h = ("| block | params | lib | flops off→on | area off→on | min period off→on (ps) "
         "| speed-up | AIG levels | verify |\n|---|---|---|---|---|---|---|---|---|\n")
    lines = []
    for r in rows:
        a, b = r["off"], r["on"]
        p = ", ".join(f"{k}={v}" for k, v in r["params"].items())
        if not (a.get("ok") and b.get("ok")):
            err = (a.get("error") or b.get("error") or "").splitlines()[-1:] or [""]
            lines.append(f"| {r['ip']} | {p} | {r['lib']} | error: {err[0][:80]} | | | | | |")
            continue
        lv = " ".join(f"{c.get('period_before_levels')}→{c.get('period_after_levels')}"
                      for c in b.get("classes", []) if "period_before_levels" in c)
        v = b.get("verify", {})
        vs = ("PROVED" if "PROVED" in v.get("proof", "") and "FAIL" in v.get("control_delay", "")
              else (v.get("proof", "—").split(": ", 1)[-1].split("  (")[0] if v else "—"))
        sp = a["min_period_ps"] / b["min_period_ps"] if b["min_period_ps"] else 0
        lines.append(f"| {r['ip']} | {p} | {r['lib']} | {a['flops']}→{b['flops']} | "
                     f"{a['area']:.2f}→{b['area']:.2f} | {a['min_period_ps']:.0f}→"
                     f"{b['min_period_ps']:.0f} | {sp:.2f}× | {lv} | {vs} |")
    return h + "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--lib", nargs="+", default=["asap7", "gt3"])
    ap.add_argument("--blocks", nargs="+", default=BLOCKS)
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("-j", type=int, default=8)
    ap.add_argument("--out", type=Path, default=HERE.parent / "results-retime")
    a = ap.parse_args()
    out = a.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = [(ip, p, e, lib, a.verify, out) for lib in a.lib for ip, p, e in cases(a.blocks)]
    rows = []
    with ProcessPoolExecutor(a.j) as ex:
        futs = [ex.submit(job, w) for w in work]
        for f in as_completed(futs):
            ip, params, lib, off, on = f.result()
            rows.append({"ip": ip, "params": params, "lib": lib, "off": off, "on": on})
            ok = off.get("ok") and on.get("ok")
            msg = (f"{off['min_period_ps']:.0f}->{on['min_period_ps']:.0f} ps, "
                   f"flops {off['flops']}->{on['flops']}") if ok else "error"
            print(f"[sweep] {lib} {tag(ip, params)}: {msg}", flush=True)
    rows.sort(key=lambda r: (r["lib"], BLOCKS.index(r["ip"]) if r["ip"] in BLOCKS else 99,
                             json.dumps(r["params"], sort_keys=True)))
    (out / "summary.json").write_text(json.dumps(rows, indent=1) + "\n")
    (out / "summary.md").write_text(
        f"# Retiming on the pipelined blocks (min period, STA at {PERIOD_PS} ps)\n\n"
        + table(rows))
    print(f"[sweep] {out / 'summary.md'}")


if __name__ == "__main__":
    main()
