#!/usr/bin/env python3
"""Formal property checks of a block (flow/formal.py).

    tools/formal/run.sh python3 flow/formal.py DW_fifo_s1_sf [--out DIR] [--rtl-dir DIR]

Runs inside the formal container (tools/formal/), which provides sby and
the solvers. For each configuration of the block's manifest `formal:` key
it writes a SymbiYosys file over

    tests/formal/<family>/<NAME>_fv.v     harness: DUT + properties
    tests/formal/<family>/<NAME>_props.v  port-level assert / assume / cover
    the block's RTL files (manifest.rtl_files)

and runs every task. Verdicts per task: PROVEN (prove, all asserts hold
for all time), PASS(n) (bmc to depth n), COVERED (every cover reached),
FAIL (counterexample: <dir>/<task>/engine_*/trace.vcd; "FAIL(frame n, no
trace)" when ABC found one but its trace could not be converted -- rerun the
`bmc` task for a waveform), UNKNOWN(induction) (smtbmc k-induction: no
failure within k steps but the step is not inductive -- add a `bmc` task
for real counterexamples), TIMEOUT, ERROR (a tool problem, no verdict).

Formal settings: the manifest entry's `formal:` key, or else a sidecar file
tests/formal/<dir>/<NAME>.formal.yaml holding the same mapping (so blocks can
be added without touching the shared manifest files). Fields (all optional
except tasks):

    formal:
      dir: orig                 # tests/formal/<dir>/ (default: the family)
      tasks: [prove, cover]     # prove | bmc | cover
      engine: abc pdr           # prove engine (default abc pdr)
      bmc_engine: smtbmc yices  # bmc engine (e.g. smtbmc bitwuzla, abc bmc3)
      depth: 20                 # bmc / cover depth
      k: 20                     # induction depth for an smtbmc prove (default: depth)
      multiclock: false         # true for several clocks or mixed edges
      timeout: 600              # seconds per task
      configs: [{...}]          # default: every manifest configuration

A configuration may carry its own `formal:` mapping overriding tasks, engine,
depth or timeout for that configuration only, e.g.
`{order: 7, formal: {tasks: [bmc, cover], depth: 16}}`.

Reference blocks: a library block the properties instantiate (e.g. a
DW_fp_div computing the expected value) is loaded from the unmodified
rtl/ sources under a `ref_` prefix (module and every library module it
uses), so it never shares a mutated file or a helper with the DUT in
flow/controls.py --formal runs.

Helper invariants (flow/formal.py): an optional <NAME>_aux.v holds
module <NAME>_aux, which the harness instantiates as `aux` under
`ifdef CIP_AUX` (defined for the prove task when the file exists; bmc and
cover run without the lemmas). Its input ports named
dut__<sig> / props__<sig> are wired after flattening to the internal signal
<sig> of the harness's `dut` / `props` instance (Yosys has neither bind nor
hierarchical references); other ports are connected by the harness.

--rtl-dir points the DW sources at a mutated copy (flow/controls.py
--formal), like CIP_RTL_DIR. Exit status 1 unless every task passes.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIB = HERE.parent
sys.path.insert(0, str(HERE))


def _tag(params: dict) -> str:
    return "_".join(f"{k}{v}" for k, v in params.items()) or "default"


def formal_spec(ip: str):
    """(formal settings, property directory) for a block, or (None, None):
    the manifest entry's `formal:` key, else tests/formal/*/<ip>.formal.yaml."""
    import yaml
    from manifest import MANIFEST
    f = (MANIFEST.get(ip) or {}).get("formal")
    if f:
        return f, LIB / "tests" / "formal" / f.get("dir", MANIFEST[ip].get("category", ""))
    side = sorted((LIB / "tests" / "formal").glob(f"*/{ip}.formal.yaml"))
    if side:
        return yaml.safe_load(side[0].read_text()), side[0].parent
    return None, None


def config_params(c: dict) -> dict:
    """A formal configuration's parameters (without its `formal:` overrides)."""
    return {k: v for k, v in c.items() if k != "formal"}


def _ref_files(props: Path, ip: str, wd: Path) -> list[Path]:
    """Pristine copies of the library blocks the properties instantiate,
    renamed ref_<name>, and the properties rewritten to use them."""
    import manifest
    pristine = {"dw": LIB / "rtl" / "dw", "cw": LIB / "rtl" / "cw"}
    src = lambda n: pristine["cw" if n.startswith("CW_") else "dw"] / f"{n}.v"
    text = props.read_text()
    todo = [n for n in manifest._INST.findall(text) if n != ip and src(n).exists()]
    if not todo:
        return [props]
    names, files = [], []
    while todo:
        n = todo.pop(0)
        if n in names or not src(n).exists():
            continue
        names.append(n)
        files.append(src(n))
        todo += manifest._INST.findall(src(n).read_text())
    pat = re.compile(r"\b(" + "|".join(map(re.escape, names)) + r")\b")
    wd.mkdir(parents=True, exist_ok=True)
    out = []
    for f in files:
        o = wd / f"ref_{f.name}"
        o.write_text(pat.sub(r"ref_\1", f.read_text()))
        out.append(o)
    o = wd / props.name
    o.write_text(pat.sub(r"ref_\1", text))
    return [*out, o]


def _aux_connects(files: list[Path]) -> str:
    aux = [p for p in files if p.name.endswith("_aux.v")]
    if not aux:
        return ""
    names = sorted(set(re.findall(r"\b((?:dut|props)__\w+)", aux[0].read_text())))
    # only the proof needs the helper invariants (they are lemmas): BMC and
    # cover run without them, which keeps a BMC from also having to check them
    return "\n".join(f"prove: connect -set \\aux.{n} \\{n.replace('__', '.', 1)}" for n in names) + "\n"


def sby_text(ip: str, params: dict, f: dict, files: list[Path]) -> str:
    tasks = f["tasks"]
    depth = int(f.get("depth", 20))
    eng = f.get("engine", "abc pdr")
    opts, engines = [], []
    for t in tasks:
        if t == "prove":
            opts.append("prove: mode prove")
            if eng.startswith("smtbmc"):
                opts.append(f"prove: depth {int(f.get('k', depth))}")
            engines.append(f"prove: {eng}")
        elif t == "bmc":
            opts += ["bmc: mode bmc", f"bmc: depth {depth}"]
            engines.append(f"bmc: {f.get('bmc_engine', 'smtbmc yices')}")
        elif t == "cover":
            opts += ["cover: mode cover", f"cover: depth {depth}"]
            engines.append("cover: smtbmc yices")
        else:
            raise SystemExit(f"{ip}: unknown formal task {t!r}")
    if f.get("multiclock"):
        opts.append("multiclock on")
    chp = "\n".join(f"chparam -set {k} {v} {ip}_fv" for k, v in params.items())
    aux = any(p.name.endswith("_aux.v") for p in files)
    reads = "\n".join(f"read_verilog -formal {p.name}" if not (aux and p.name.endswith("_fv.v")) else
                      "\n".join(f"{t}: read_verilog -formal{' -DCIP_AUX' if t == 'prove' else ''} {p.name}"
                                for t in tasks)
                      for p in files)
    return f"""[tasks]
{chr(10).join(tasks)}

[options]
{chr(10).join(opts)}

[engines]
{chr(10).join(engines)}

[script]
{reads}
{chp}
prep -top {ip}_fv
# 'x' constants (out-of-range selects and modulo at non-power-of-two sizes,
# some only appear once the design is lowered) become free values: sound for
# proofs (it can only add behaviour), and the AIGER engines need it
flatten
{_aux_connects(files)}techmap
opt -fast
setundef -anyseq
# public names for those free values, so counterexample traces convert
rename -witness

[files]
{chr(10).join(str(p) for p in files)}
"""


def run(ip: str, out: Path, rtl_dir: str | None = None, only_params: dict | None = None) -> dict:
    if rtl_dir:
        os.environ["CIP_RTL_DIR"] = rtl_dir
    import importlib
    import manifest
    importlib.reload(manifest)
    m = manifest.entry(ip)
    f, d = formal_spec(ip)
    if not f:
        raise SystemExit(f"{ip}: no `formal:` key in the manifest and no tests/formal/*/{ip}.formal.yaml")
    for p in (d / f"{ip}_props.v", d / f"{ip}_fv.v"):
        if not p.exists():
            raise SystemExit(f"{ip}: missing {p}")
    aux = [d / f"{ip}_aux.v"] if (d / f"{ip}_aux.v").exists() else []
    files = [*manifest.rtl_files(ip), *_ref_files(d / f"{ip}_props.v", ip, out / ip / "ref"),
             d / f"{ip}_fv.v", *aux]
    res = {}
    for c in f.get("configs") or m["configs"]:
        params = config_params(c)
        if only_params is not None and params != only_params:
            continue
        fc = {**f, **(c.get("formal") or {})}
        wd = out / ip / _tag(params)
        wd.mkdir(parents=True, exist_ok=True)
        (wd / "fv.sby").write_text(sby_text(ip, params, fc, files))
        verdicts = {}
        for t in fc["tasks"]:
            try:
                subprocess.run(["sby", "-f", "-d", str(wd / t), str(wd / "fv.sby"), t],
                               capture_output=True, text=True, timeout=int(fc.get("timeout", 600)))
                st = (wd / t / "status").read_text().split()[0] if (wd / t / "status").exists() else "ERROR"
                if st == "ERROR":
                    # ABC found a counterexample but turning it into a trace
                    # failed (free values from `setundef` are not always
                    # mappable): still a FAIL; rerun with `bmc` for a waveform
                    lf = wd / t / "logfile.txt"
                    log = lf.read_text() if lf.exists() else ""
                    m_ = re.search(r"was asserted in frame (\d+)", log)
                    if m_:
                        st = f"FAIL(frame {m_.group(1)}, no trace)"
                    elif "returned pass for basecase" in log and "trace [induction]" in log:
                        # k-induction: no failure within k steps, step not
                        # inductive: no verdict (a BMC task finds real failures)
                        st = "UNKNOWN(induction)"
            except subprocess.TimeoutExpired:
                st = "TIMEOUT"
            ok_name = {"prove": "PROVEN", "bmc": f"PASS({fc.get('depth', 20)})", "cover": "COVERED"}[t]
            verdicts[t] = ok_name if st == "PASS" else st
        res[_tag(params)] = verdicts
    if res:
        (out / ip / "result.json").write_text(json.dumps(res, indent=1))   # per block: safe in parallel
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ips", nargs="+")
    ap.add_argument("--out", type=Path, default=LIB / "results" / "formal")
    ap.add_argument("--rtl-dir")
    a = ap.parse_args()
    ok = True
    allres = {}
    for ip in a.ips:
        r = run(ip, a.out, a.rtl_dir)
        allres[ip] = r
        for cfg, v in r.items():
            good = all(x in ("PROVEN", "COVERED") or x.startswith("PASS(") for x in v.values())
            ok &= good
            print(f"{'ok  ' if good else 'FAIL'} {ip} {cfg}: " + ", ".join(f"{k} {x}" for k, x in v.items()))
    (a.out / "last.json").write_text(json.dumps(allres, indent=1))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
