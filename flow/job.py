#!/usr/bin/env python3
"""One regression job: spec check, or synthesis + netlist check, for one IP
configuration. Run by regress.py in a process pool (the circt_flow stages
read environment variables, so jobs must not share a process).

    job.py spec  <ip> '<params json>' <outdir>
    job.py synth <ip> '<params json>' <lib> <outdir>

Writes <outdir>/result.json. What each block gets is driven by its manifest
entry (flow/manifest.py documents the keys).
"""
from __future__ import annotations

import importlib
import json
import os
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import equiv  # noqa: E402
import tb  # noqa: E402
from manifest import (clocks, entry, is_sim_only, resets, rtl_files,  # noqa: E402
                      sim_timeout, spec_files)
from run_ip import LIBROOT, YOSYS, is_public_lib, resolve_lib, synthesize  # noqa: E402

# regress.py --out sets CIP_CELL_CACHE so the cell models follow the results.
CELL_CACHE = Path(os.environ.get("CIP_CELL_CACHE", LIBROOT / "results" / ".cells"))

# Old name, kept for flow/controls.py.
manifest_entry = entry


def sim_kw(m: dict) -> dict:
    """Testbench options shared by the spec and gate-level simulations."""
    return dict(clocks=clocks(m), resets=resets(m), tie_high=m.get("tie_high", ()),
                tie_low=m.get("tie_low", ()), bias=m.get("bias"),
                dont_care=m.get("dont_care"), edge_offset=m.get("edge_offset", 0),
                vectors=m.get("vectors", 20000 if m["kind"] == "seq" else 4000))


def spec_job(ip: str, params: dict, out: Path) -> dict:
    m = entry(ip)
    if m.get("spec_hook"):
        mod, fn = m["spec_hook"].split(":")
        sys.path.insert(0, str(HERE / "hooks"))
        return getattr(importlib.import_module(mod), fn)(ip, params, out)
    files = [*rtl_files(ip), *spec_files(ip)]
    if m["kind"] == "comb":
        chk = f"{ip}_chk"
        if not is_sim_only(ip, params):
            g = " ".join(f"-G {k}={v}" for k, v in params.items())
            script = (f"read_slang -D SYNTHESIS --top {chk} {g} {' '.join(map(str, files))}\n"
                      f"hierarchy -top {chk}\nproc\nflatten\nopt_clean\n"
                      f"sat -verify -prove ok 1 -timeout 300 {chk}\n")
            try:
                p = subprocess.run([str(YOSYS), "-p", script], capture_output=True,
                                   text=True, timeout=400)
                (out / "spec_sat.log").write_text(script + p.stdout + p.stderr)
                if p.returncode == 0 and "SUCCESS" in p.stdout:
                    return {"spec": "PROVEN"}
                # the solver's own marker; the script text also says "-timeout"
                if "TIMEOUT!" not in p.stdout:
                    return {"spec": "FAIL", "detail": (p.stdout + p.stderr)[-1500:]}
            except subprocess.TimeoutExpired:
                pass
        pl = tb.ports(chk, files, params)
        ok, txt = tb.run(tb.check_ok_tb(pl, chk, params, vectors=m.get("vectors", 4000)),
                         files, out, "spec_tb", timeout=sim_timeout(ip, 3600))
        return {"spec": "SIM_PASS" if ok else "FAIL", **({} if ok else {"detail": txt})}
    # sequential: implementation vs reference model
    pl = tb.ports(ip, rtl_files(ip), params)
    text = tb.compare_tb(pl, f"{ip}_ref", params, ip, params, **sim_kw(m))
    ok, txt = tb.run(text, files, out, "spec_tb", timeout=sim_timeout(ip, 3600))
    return {"spec": "SIM_PASS" if ok else "FAIL", **({} if ok else {"detail": txt})}


def synth_job(ip: str, params: dict, libname: str, out: Path) -> dict:
    m = entry(ip)
    lib = resolve_lib(libname)
    files = rtl_files(ip)
    s = synthesize(ip, files, params, lib, out)
    res = {k: s[k] for k in ("cells", "area", "seq_area", "runtime_s")}
    if not is_public_lib(lib):
        res["publishable"] = False
    res["cell_types"] = s["cell_types"]
    netlist = Path(s["netlist"])
    verdict = "SKIPPED"
    if not is_sim_only(ip, params):
        try:
            verdict = equiv.check(ip, files, params, netlist, lib, out,
                                  seq_depth=m.get("bmc_depth", 8),
                                  sequential=(m["kind"] == "seq"))
        except subprocess.TimeoutExpired:
            verdict = "TIMEOUT"
    res["equiv"] = verdict
    if verdict != "PASS":
        # gate-level random simulation, RTL vs netlist
        # a non-public liberty's cell models stay inside its NOT_PUBLISHABLE directory
        cells = tb.cell_models(lib, CELL_CACHE if is_public_lib(lib) else out / ".cells",
                               randinit=True)
        gate = tb.renamed_netlist(netlist, ip, f"{ip}__gate", out / "gate.v")
        pl = tb.ports(ip, files, params)
        text = tb.compare_tb(pl, ip, params, f"{ip}__gate", {}, **sim_kw(m))
        ok, txt = tb.run(text, [*files, cells, gate], out, "gate_tb", timeout=sim_timeout(ip, 3600))
        res["gate_sim"] = "SIM_PASS" if ok else "FAIL"
        if not ok:
            res["detail"] = txt
    return res


def main():
    mode, ip, params = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
    out = Path(sys.argv[-1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    try:
        res = spec_job(ip, params, out) if mode == "spec" else synth_job(ip, params, sys.argv[4], out)
    except Exception as e:  # recorded, not raised: the regression keeps going
        res = {"error": f"{type(e).__name__}: {str(e)[-2000:]}"}
    res.update(ip=ip, params=params, mode=mode, wall_s=round(time.time() - t0, 1))
    if mode == "synth":
        res["lib"] = sys.argv[4]
    (out / "result.json").write_text(json.dumps(res, indent=2))
    print(json.dumps({k: v for k, v in res.items() if k not in ("cell_types", "detail")}))


if __name__ == "__main__":
    main()
