#!/usr/bin/env python3
"""Yardstick for circt-abc's retiming: Yosys + ABC's own retiming.

    yosys_retime.py --top T [-G k=v ...] --lib asap7|gt3 --clock CLK --period PS
                    --out DIR [--no-retime] files...

synth -flatten, then `abc -dff -D <period>` (ABC sees the flops and runs its
`dretime` delay-driven retiming in the mapping script), dfflibmap and a final
`abc -liberty` for the remaining logic; timed with sta_ip.py under the same
constraints as run_ip.py. Public libraries only.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from run_ip import YOSYS, CIRCT_ABC  # noqa: E402
from sta_ip import time_block  # noqa: E402

sys.path.insert(0, str(CIRCT_ABC / "scripts"))


def pack_libs(name: str):
    from circt_flow import profile as prof  # noqa: F401
    from circt_flow.config import FlowConfig
    out = Path("/tmp") if False else None
    import tempfile
    d = Path(tempfile.mkdtemp(prefix="ysret_"))
    y = d / "f.yaml"
    y.write_text(f"design:\n  top_module: x\n  clock_period_ps: 1000\npdk:\n  profile: {name}\n")
    cfg = FlowConfig.load(y, d / "o") if hasattr(FlowConfig, "load") else FlowConfig(y, d / "o")
    return [Path(p) for p in cfg.design.synth_lib_tt], list(getattr(cfg.design, "dont_use", []) or [])


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--top", required=True)
    ap.add_argument("-G", action="append", default=[])
    ap.add_argument("--lib", required=True)
    ap.add_argument("--clock", required=True)
    ap.add_argument("--period", type=float, required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--no-retime", action="store_true")
    a = ap.parse_args()
    out = a.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    libs, dont_use = pack_libs(a.lib)
    lib = libs[0] if len(libs) == 1 else out / "merged.lib"
    if len(libs) > 1:
        from circt_flow import modes  # noqa: F401
        lib = next(p for p in libs if "merged" in p.name) if any("merged" in p.name for p in libs) else libs[0]
    params = " ".join(f"-set {k} {v}" for k, v in (g.split("=", 1) for g in a.G))
    dnu = " ".join(f"-dont_use {x}" for x in dont_use)
    netlist = out / "netlist.v"
    dff = "" if a.no_retime else f"abc -dff -D {a.period} -liberty {lib} {dnu}; "
    script = (f"read_verilog -sv -DSYNTHESIS {' '.join(str(f.resolve()) for f in a.files)}; "
              f"chparam {params} {a.top}; " if params else
              f"read_verilog -sv -DSYNTHESIS {' '.join(str(f.resolve()) for f in a.files)}; ")
    script += (f"hierarchy -top {a.top}; synth -flatten -noabc -top {a.top}; "
               f"{dff}"
               f"dfflegalize -cell $_DFF_P_ 01 -cell $_DFF_PN0_ 01 -cell $_DFF_PN1_ 01; "
               f"dfflibmap -liberty {lib} {dnu}; "
               f"abc -D {a.period} -liberty {lib} {dnu}; opt_clean; "
               f"stat -liberty {lib}; write_verilog -noattr -noexpr {netlist}")
    abc = Path(str(YOSYS) + "-abc")
    script = re.sub(r"(^|; )abc -", lambda m: f"{m.group(1)}abc -exe {abc} -", script)
    p = subprocess.run([str(YOSYS), "-p", script], capture_output=True, text=True)
    (out / "yosys.log").write_text(p.stdout + p.stderr)
    if p.returncode:
        raise SystemExit(f"yosys failed, see {out / 'yosys.log'}")
    area = float(re.findall(r"Chip area for (?:top )?module .*?: ([0-9.]+)", p.stdout)[-1])
    from run_ip import _is_flop
    cells = re.findall(r"^\s+(\d+)\s+(?:[0-9.]+\s+)?(\S+)$", p.stdout.split("Printing statistics")[-1], re.M)
    flops = sum(int(n) for n, c in cells if _is_flop(c, lib))
    io = (0.0, 0.0)
    from circt_flow import modes
    fo = modes.flop_overhead(libs, exclude=dont_use)
    io = (fo["clk_to_q_ps"], fo["setup_ps"])
    t = time_block(netlist, a.top, a.clock, a.period, libs, out / "sta", str(YOSYS), io)
    res = {"area": area, "flops": flops, "min_period_ps": t["min_period_ps"],
           "critical_path": t.get("critical_path"), "retime": not a.no_retime}
    (out / "stat.json").write_text(json.dumps(res, indent=1) + "\n")
    print(json.dumps(res))


if __name__ == "__main__":
    main()
