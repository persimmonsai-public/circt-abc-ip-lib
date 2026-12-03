"""Simulation of a spec hook's vector-file testbench: the testbench reads
vec_in.hex in its directory and writes vec_out.hex there; the hook compares
the results with its reference.

    run(ip, tb, files, out, timeout) -> (error or None, process, simulator)

Simulator (manifest key `spec_sim`, per block): "verilator" (the default when
Verilator is found: VERILATOR, else on PATH) or "icarus". Verilator compiles the design
to C++: a large combinational block simulates orders of magnitude faster than
in Icarus (binary32 sine/cosine, 60,000 vectors: 10 s against over 2 h, the
same outputs). It is two-state, so an X or Z the RTL would produce reads as 0
or 1 here; undriven outputs are caught by flow/lint.py (Verilator -Wall), and
`spec_sim: icarus` keeps four-state simulation for a block that needs it.
The gate-level simulation (flow/tb.py) stays on Icarus.
"""
from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

from manifest import entry
from tb import IVERILOG_BIN as IVERILOG

# Verilator: VERILATOR (the binary), else verilator on PATH; none: Icarus
VERILATOR = os.environ.get("VERILATOR") or shutil.which("verilator")
SIMULATORS = ("verilator", "icarus")


def simulator(ip: str) -> str:
    s = entry(ip).get("spec_sim")
    if s is None:
        return "verilator" if VERILATOR and Path(VERILATOR).exists() else "icarus"
    if s not in SIMULATORS:
        raise ValueError(f"{ip}: spec_sim must be one of {SIMULATORS}, got {s!r}")
    return s


def run(ip: str, tb: Path, files, out: Path, timeout: int):
    """Compile `tb` (top module `tb`) with `files` and run it in `out`.
    (None, process, simulator) when it ran; (message, None, simulator) when
    it did not compile."""
    sim = simulator(ip)
    files = [str(f) for f in files]
    if sim == "verilator":
        # -j 1: the regression runs many jobs at once; warnings are flow/lint.py's business
        c = subprocess.run([str(VERILATOR), "--binary", "-j", "1", "-O3", "-DSYNTHESIS",
                            "-Wno-fatal", "-Wno-lint", "-Wno-style", "--top-module", "tb",
                            "--Mdir", str(out / "obj_dir"), str(tb), *files],
                           capture_output=True, text=True)
        exe = [str(out / "obj_dir" / "Vtb")]
    else:
        vvp = out / (tb.stem + ".vvp")
        c = subprocess.run([str(IVERILOG / "iverilog"), "-g2012", "-DSYNTHESIS", "-s", "tb",
                            "-o", str(vvp), str(tb), *files],
                           capture_output=True, text=True)
        exe = [str(IVERILOG / "vvp"), "-n", str(vvp)]
    if c.returncode != 0:
        return f"COMPILE ERROR ({sim}): " + (c.stdout + c.stderr)[-1500:], None, sim
    r = subprocess.run(exe, cwd=out, capture_output=True, text=True, timeout=timeout)
    return None, r, sim
