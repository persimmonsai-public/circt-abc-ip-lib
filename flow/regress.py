#!/usr/bin/env python3
"""Run the whole library regression and write results/summary.{json,md}.

For every block and configuration in tests/manifest.yaml (+ manifest.d/):
  1. spec   -- the RTL against its specification (once, library independent)
  2. synth  -- circt-abc synthesis on each library, then the netlist against
               the RTL (formal, or gate-level simulation where noted)

    regress.py [--libs sky130hd,nangate45] [--only DW01_add,DW_div] [-j 16]
    regress.py --spec-only [--quick]   (no circt-abc needed: what CI runs;
                                        --quick: each block's first config)
Exit status 1 if any job failed.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path


HERE = Path(__file__).resolve().parent
LIBROOT = HERE.parent
sys.path.insert(0, str(HERE))
from manifest import CHIPWARE, MANIFEST  # noqa: E402
CW_WRAPPERS = sorted(p.stem for p in (LIBROOT / "rtl" / "cw").glob("CW_*.v")
                     if p.stem not in MANIFEST)


def tag(params: dict) -> str:
    return "_".join(f"{k}{v}" for k, v in params.items()) or "default"


def run_job(args, out: Path) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    with open(out / "job.log", "w") as log:
        subprocess.run([sys.executable, str(HERE / "job.py"), *args, str(out)],
                       stdout=log, stderr=subprocess.STDOUT, cwd=HERE)
    try:
        return json.loads((out / "result.json").read_text())
    except FileNotFoundError:
        return {"error": "job crashed; see job.log"}


def fmt_cfg(p):
    return ", ".join(f"{k}={v}" for k, v in p.items())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--libs", default="sky130hd,nangate45")
    ap.add_argument("--only", default="")
    ap.add_argument("-j", "--jobs", type=int, default=min(16, os.cpu_count() or 4))
    ap.add_argument("--out", type=Path, default=LIBROOT / "results")
    ap.add_argument("--spec-only", action="store_true",
                    help="only the spec checks (no synthesis, no circt-abc)")
    ap.add_argument("--quick", action="store_true",
                    help="only the first configuration of each block")
    ap.add_argument("--summary-only", action="store_true",
                    help="rebuild summary.md from the result.json files on disk")
    a = ap.parse_args()
    a.out = a.out.resolve()
    os.environ["CIP_CELL_CACHE"] = str(a.out / ".cells")   # inherited by job.py
    libs = [] if a.spec_only else a.libs.split(",")
    only = set(filter(None, a.only.split(",")))
    jobs = []
    for ip, m in MANIFEST.items():
        if only and ip not in only:
            continue
        for p in m["configs"][:1] if a.quick else m["configs"]:
            jobs.append((ip, p, None, ["spec", ip, json.dumps(p)], a.out / "spec" / ip / tag(p)))
            for lib in libs:
                jobs.append((ip, p, lib, ["synth", ip, json.dumps(p), lib],
                             a.out / lib / ip / tag(p)))
    if CHIPWARE and libs:
        for ip in CW_WRAPPERS:
            if not only or ip in only:
                jobs.append((ip, {}, "sky130hd", ["synth", ip, "{}", "sky130hd"],
                             a.out / "sky130hd" / ip / "default"))
    if a.summary_only:
        results = []
        for ip, p, lib, _, out in jobs:
            f = out / "result.json"
            r = json.loads(f.read_text()) if f.exists() else {"error": "not run"}
            r.update(ip=ip, params=p, lib=lib)
            results.append(r)
        sys.exit(0 if write_summary(results, libs, a.out) else 1)
    print(f"[regress] {len(jobs)} jobs, {a.jobs} in parallel", flush=True)
    with ThreadPoolExecutor(a.jobs) as ex:
        futs = [(j, ex.submit(run_job, j[3], j[4])) for j in jobs]
        results = []
        for (ip, p, lib, _, out), f in futs:
            r = f.result()
            r.update(ip=ip, params=p, lib=lib)
            results.append(r)
            v = r.get("spec") or r.get("equiv") or "?"
            if r.get("gate_sim"):
                v += f"/{r['gate_sim']}"
            print(f"  {ip:18s} {fmt_cfg(p):48s} {lib or 'spec':10s} "
                  f"{r.get('error', v)[:60]}", flush=True)
    sys.exit(0 if write_summary(results, libs, a.out) else 1)


def ok(r):
    if "error" in r:
        return False
    if r["lib"] is None:
        return r.get("spec") in ("PROVEN", "SIM_PASS")
    return r.get("equiv") == "PASS" or r.get("gate_sim") == "SIM_PASS"


def write_summary(results, libs, out: Path):
    (out / "summary.json").write_text(json.dumps(results, indent=2))
    by = {}
    for r in results:
        by.setdefault((r["ip"], tag(r["params"])), {})[r["lib"]] = r
    n_ok = sum(ok(r) for r in results)
    private = sorted({r["lib"] for r in results if r.get("publishable") is False})
    lines = [
        "# Regression summary", "",
        *([f"**NOT PUBLISHABLE:** synthesized on non-public liberties ({', '.join(private)}).", ""]
          if private else []),
        f"{n_ok}/{len(results)} jobs passed. Spec: PROVEN = SAT proof over all inputs; "
        "SIM_PASS = random simulation. Netlist: PASS = formal equivalence with the RTL; "
        "BOUNDED(n) = bounded from reset; /SIM_PASS = gate-level simulation.", "",
        "| block | config | spec | " + " | ".join(
            f"{l} cells | {l} area (um^2) | {l} netlist" for l in libs) + " |",
        "|---|---|---|" + "---|---|---|" * len(libs),
    ]
    for (ip, t), d in by.items():
        s = d.get(None, {})
        row = [ip, fmt_cfg(s.get("params") or next(iter(d.values()))["params"]),
               s.get("spec", s.get("error", "-"))[:40]]
        for l in libs:
            r = d.get(l, {})
            if "error" in r:
                row += ["-", "-", "ERROR"]
                continue
            v = r.get("equiv", "-")
            if r.get("gate_sim"):
                v = f"{v}/{r['gate_sim']}"
            row += [str(r.get("cells", "-")), f"{r.get('area', 0):.1f}", v]
        lines.append("| " + " | ".join(row) + " |")
    fails = [r for r in results if not ok(r)]
    if fails:
        lines += ["", "## Failures", ""]
        for r in fails:
            lines.append(f"- {r['ip']} {fmt_cfg(r['params'])} {r['lib'] or 'spec'}: "
                         f"{(r.get('error') or r.get('detail') or '')[:300]!r}")
    (out / "summary.md").write_text("\n".join(lines) + "\n")
    print(f"[regress] {n_ok}/{len(results)} passed -> {out / 'summary.md'}")
    return n_ok == len(results)


if __name__ == "__main__":
    main()
