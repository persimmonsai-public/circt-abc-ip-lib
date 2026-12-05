#!/usr/bin/env python3
"""Synthesize one IP configuration through the circt-abc flow.

The front end is the same one the CVA6 driver (run_cva6.py) uses --
circt-verilog stopped at LLHD, strip-simulation-constructs, then the
explicit LLHD lowering sequence -- and everything after the core MLIR is
circt-abc's own stage functions, unmodified (circt_flow.stages).

Usage:
    run_ip.py --top DW01_add --param width=32 --lib sky130hd --out results/x \
              rtl/core/*.v rtl/dw/DW01_add.v

The netlist lands at <out>/1_synth/<top>.v. A stat summary (cells, area)
is written to <out>/stat.json.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIBROOT = HERE.parent
CIRCT_ABC = Path(os.environ.get("CIRCT_ABC_ROOT", LIBROOT.parent / "circt-abc"))
sys.path.insert(0, str(CIRCT_ABC / "scripts"))
# circt_flow is imported in synthesize(): the spec checks, which import this
# module for YOSYS and the liberty names, run without a circt-abc checkout.

CIRCT_BIN = CIRCT_ABC / "third_party" / "circt" / "build" / "bin"
CIRCT_VERILOG = Path(os.environ.get("CIRCT_VERILOG", CIRCT_BIN / "circt-verilog"))
CIRCT_OPT = Path(os.environ.get("CIRCT_OPT", CIRCT_BIN / "circt-opt"))
CIRCT_ABC_OPT = Path(os.environ.get(
    "CIRCT_ABC_OPT", CIRCT_ABC / "mapper" / "build" / "bin" / "circt-abc-opt"))
YOSYS = Path(os.environ.get("YOSYS", CIRCT_ABC / "third_party" / "yosys" / "build" / "yosys"))

# Public, redistributable liberties only (tech/fetch_libs.sh, NOTICE). Never point
# this library's tests at an NDA PDK: results/ would then hold PDK data.
# resolve_lib refuses any other liberty unless CIP_ALLOW_PRIVATE_LIB=1, and
# synthesize() then marks the output directory NOT_PUBLISHABLE.
LIBS = {
    "sky130hd": LIBROOT / "tech" / "sky130hd" / "sky130hd_tt.lib",
    "nangate45": LIBROOT / "tech" / "nangate45" / "nangate45_typ.lib",
}

# Same sequence the CVA6 full-design miter proved: unroll before deseq.
_LP = "--llhd-lower-processes=assume-complete-sensitivity=true"
# Inlining runs first, on its own: circt-abc-opt (strip-simulation-
# constructs) does not register the func dialect a Verilog function call
# imports as.
INLINE_SEQ = ["--llhd-wrap-procedural-ops", "--llhd-inline-calls", "--symbol-dce"]
LLHD_SEQ = [
    "--llhd-mem2reg", "--llhd-hoist-signals",
    "--llhd-unroll-loops", "--cse", "--canonicalize",
    "--llhd-deseq", _LP, "--cse", "--canonicalize",
    "--llhd-unroll-loops", "--cse", "--canonicalize",
    "--llhd-remove-control-flow", "--cse", "--canonicalize",
    "--llhd-combine-drives", "--llhd-sig2reg", _LP,
    "--cse", "--canonicalize", "--map-arith-to-comb",
]


# Public circt-abc tech packs (persimmonsai-public/circt-abc-techpack-<name>):
# the flow resolves their liberties itself (a checkout beside circt-abc, or
# CIRCT_ABC_TECH_PATH). Everything in them is public.
PACKS = ("asap7", "gt3")


def resolve_lib(name: str):
    """A public liberty's path, or a public tech pack's name (a str)."""
    if name in PACKS:
        return name
    if name in LIBS:
        p = LIBS[name]
    elif os.environ.get("CIP_ALLOW_PRIVATE_LIB") == "1":
        p = Path(name)
    else:
        raise ValueError(f"liberty {name!r} is not one of the public libraries "
                         f"({', '.join(LIBS)}); set CIP_ALLOW_PRIVATE_LIB=1 to use "
                         "another, and its results are marked not publishable")
    if not p.exists():
        raise SystemExit(f"liberty not found: {p} (run tech/fetch_libs.sh)")
    return p.resolve()


def is_public_lib(lib) -> bool:
    if isinstance(lib, str):
        return lib in PACKS
    return lib.resolve() in {p.resolve() for p in LIBS.values()}


def lib_label(lib) -> str:
    return lib if isinstance(lib, str) else lib.stem


def run(label: str, cmd, log) -> None:
    t0 = time.time()
    p = subprocess.run([str(c) for c in cmd], capture_output=True, text=True)
    log.write(f"== {label}\n$ {' '.join(map(str, cmd))}\n{p.stdout}{p.stderr}\n")
    if p.returncode != 0:
        raise RuntimeError(f"{label} failed (rc={p.returncode}):\n{p.stderr[-3000:]}")
    log.write(f"-- {time.time() - t0:.1f}s\n")


def stat(netlist: Path, top: str, lib: Path) -> dict:
    """Cell count and area of a mapped netlist, from Yosys `stat -liberty`
    on the flattened design (the netlist keeps the residual submodules)."""
    p = subprocess.run(
        [str(YOSYS), "-q", "-p",
         f"read_liberty -lib -ignore_miss_dir {lib}; read_verilog -sv {netlist}; "
         f"hierarchy -top {top}; flatten; tee -o /dev/stdout stat -liberty {lib}"],
        capture_output=True, text=True)
    out = p.stdout
    cells = re.search(r"^\s+(\d+)\s+[\d.E+-]+\s+cells\s*$", out, re.M)
    area = re.search(r"Chip area for (?:top )?module [^:]*:\s+([\d.]+)", out)
    seq = re.search(r"used for sequential elements:\s+([\d.]+)", out)
    kinds = {m.group(2): int(m.group(1)) for m in
             re.finditer(r"^\s+(\d+)\s+[\d.E+-]+\s+(\S+)\s*$", out, re.M)
             if m.group(2) != "cells"}
    return {
        "cells": int(cells.group(1)) if cells else 0,
        "area": float(area.group(1)) if area else 0.0,
        "seq_area": float(seq.group(1)) if seq else 0.0,
        "cell_types": kinds,
        "raw": None if area else out + p.stderr,
    }


_FLOP_CACHE: dict = {}


def _is_flop(cell: str, lib: Path) -> bool:
    """A cell with an ff group in `lib` (cached per liberty)."""
    names = _FLOP_CACHE.get(lib)
    if names is None:
        text = Path(lib).read_text(errors="ignore")
        names = set()
        for m in re.finditer(r'^\s*cell\s*\(\s*"?([A-Za-z0-9_]+)"?\s*\)', text, re.M):
            nxt = text.find("cell (", m.end())
            nxt2 = text.find("cell(", m.end())
            ends = [x for x in (nxt, nxt2) if x != -1]
            body = text[m.end(): min(ends) if ends else len(text)]
            if re.search(r"^\s*ff\s*\(", body, re.M):
                names.add(m.group(1))
        _FLOP_CACHE[lib] = names
    return cell in names


def synthesize(top: str, files, params: dict, lib, out: Path,
               clock_ps: int = 2000, defines=(), clock_gating: bool = False,
               options: dict | None = None, sta_clock: str | None = None) -> dict:
    """`lib`: a liberty path or a public tech pack's name (PACKS).
    `options`: circt_flow options (flow.yaml `options:`), e.g.
    {"syn.retime.enable": True}. `sta_clock`: time the netlist with OpenSTA
    at `clock_ps` on this clock port ("-": combinational, virtual clock);
    the result goes into stat.json's "timing"."""
    from circt_flow.config import FlowConfig
    from circt_flow import stages
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    public_lib = is_public_lib(lib)
    if not public_lib:
        (out / "NOT_PUBLISHABLE").write_text(
            f"Synthesized on {lib}, not a public liberty: this directory holds\n"
            "that library's data (cell names, areas). Do not publish or commit it.\n")
    yaml_path = out / "flow.yaml"
    pdk = (f"pdk:\n  profile: {lib}\n" if isinstance(lib, str)
           else f"pdk:\n  synth_lib_tt:\n    - \"{lib}\"\n")
    opts = ""
    # Clock gating stays off unless asked for (see below); as an option in the
    # flow.yaml, since a tech pack with an ICG cell would gate otherwise.
    options = dict(options or {})
    if not clock_gating:
        options.setdefault("syn.clock_gating.enable", False)
    if options:
        import yaml
        opts = yaml.safe_dump({"options": options}, default_flow_style=False)
    yaml_path.write_text(
        f"design:\n  top_module: {top}\n  clock_period_ps: {clock_ps}\n" + pdk + opts)
    # Stubs are per-liberty, so one cached copy per library, not per run.
    cfg = FlowConfig.load(yaml_path, out, circt_abc_opt=CIRCT_ABC_OPT,
                          circt_opt=CIRCT_OPT, skip_unmappable=False)
    if isinstance(lib, str):
        libs = [Path(p) for p in cfg.design.synth_lib_tt]
        lib = Path(cfg.design.lib)
    else:
        libs = [lib]
    # (a non-public liberty's stubs stay inside its NOT_PUBLISHABLE directory)
    stubs_cache = (LIBROOT / "results" / ".stubs" if public_lib else out / ".stubs") \
        / f"{lib.stem}_stubs.sv"
    stubs_cache.parent.mkdir(parents=True, exist_ok=True)
    if cfg.stubs.exists() or cfg.stubs.is_symlink():
        cfg.stubs.unlink()
    if not stubs_cache.exists():
        stages.gen_stubs(cfg)
        shutil.move(str(cfg.stubs), stubs_cache)
    cfg.stubs.symlink_to(stubs_cache)

    # Clock gating stays off unless asked for: a building block is one
    # piece of a larger design, and whether to gate its registers is that
    # design's decision (and the public libraries' ICG cells do not carry
    # the pin_name_map clock-gate-inference matches on).
    if not clock_gating:
        os.environ["CIRCT_FLOW_NO_CLOCK_GATING"] = "1"
    t0 = time.time()
    with open(out / "flow.log", "w") as log:
        raw = out / f"{top}_raw.mlir"
        cmd = [CIRCT_VERILOG, "--ir-llhd", "-D", "SYNTHESIS", "--top", top]
        for d in defines:
            cmd += ["-D", d]
        for k, v in params.items():
            cmd += ["-G", f"{k}={v}"]
        cmd += [*files, "-o", raw]
        run("circt-verilog", cmd, log)
        inlined = out / f"{top}_inlined.mlir"
        run("inline calls", [CIRCT_OPT, *INLINE_SEQ, raw, "-o", inlined], log)
        stripped = out / f"{top}_stripped.mlir"
        run("strip-simulation-constructs",
            [CIRCT_ABC_OPT, "--strip-simulation-constructs", inlined, "-o", stripped], log)
        run("LLHD lowering", [CIRCT_OPT, *LLHD_SEQ, stripped, "-o", cfg.core_mlir_raw], log)
    # circt_flow's own stages (they print to stdout themselves).
    for st in (stages.hw_aggregate_to_comb, stages.structural_mapping,
               stages.flatten_shell, stages.merge_and_map, stages.export_netlist):
        st(cfg)
    s = stat(cfg.netlist, top, lib)
    s.update(top=top, params=params, lib=lib.stem, runtime_s=round(time.time() - t0, 1),
             netlist=str(cfg.netlist), liberties=[str(p) for p in libs])
    s["flops"] = sum(n for c, n in s["cell_types"].items() if _is_flop(c, lib))
    rt = out / "retime_report.json"
    if rt.exists():
        s["retime"] = json.loads(rt.read_text())
    if sta_clock:
        from sta_ip import time_block
        io = (0.0, 0.0)
        try:
            from circt_flow import modes
            fo = modes.flop_overhead(libs, exclude=list(getattr(cfg.design, "dont_use", None) or []))
            io = (fo["clk_to_q_ps"], fo["setup_ps"])
        except Exception as ex:  # no flop in the library: plain 0/0
            print(f"[sta] flop overhead unknown ({ex}); I/O delays 0", file=sys.stderr)
        s["timing"] = time_block(cfg.netlist, top, None if sta_clock == "-" else sta_clock,
                                 clock_ps, libs, out / "sta", str(YOSYS), io)
    (out / "stat.json").write_text(json.dumps(s, indent=2))
    return s


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--top", required=True)
    ap.add_argument("--param", "-G", action="append", default=[], help="NAME=VALUE")
    ap.add_argument("--define", "-D", action="append", default=[])
    ap.add_argument("--lib", default="sky130hd")
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--clock-ps", type=int, default=2000)
    ap.add_argument("--clock-gating", action="store_true")
    ap.add_argument("--set", action="append", default=[], metavar="NAME=VALUE",
                    help="a circt_flow option (yaml value), e.g. syn.retime.enable=true")
    ap.add_argument("--retime", action="store_true", help="= --set syn.retime.enable=true")
    ap.add_argument("--sta", metavar="CLOCK_PORT",
                    help="time the netlist with OpenSTA at --clock-ps ('-': combinational)")
    ap.add_argument("files", nargs="+", type=Path)
    a = ap.parse_args()
    params = dict(p.split("=", 1) for p in a.param)
    import yaml
    options = {k: yaml.safe_load(v) for k, v in (x.split("=", 1) for x in a.set)}
    if a.retime:
        options["syn.retime.enable"] = True
    s = synthesize(a.top, [f.resolve() for f in a.files], params,
                   resolve_lib(a.lib), a.out, a.clock_ps, a.define, a.clock_gating,
                   options=options or None, sta_clock=a.sta)
    s.pop("raw", None)
    print(json.dumps(s, indent=2))


if __name__ == "__main__":
    main()
