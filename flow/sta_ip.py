#!/usr/bin/env python3
"""Static timing of a mapped block with OpenSTA (the ORFS image's `sta`).

    sta_ip.py <netlist.v> <top> <clock-port|-> <period-ps> <liberty> [...] --out DIR

The netlist is flattened and written plain by Yosys first. Constraints: one
clock on the clock port at the period; input and output delays `io_ps`
relative to it (run_ip.py: the library flop's clock-to-Q and setup, i.e.
the block between registers, so a path that crosses a port is charged the
same flop overhead as one between the block's own registers), no wire load (the libraries this library is
tested with have none for ASAP7/GT3; for the others the default model).
A combinational block (no clock port) is timed with a virtual clock: its
critical path is input to output.

Reports, in ps: the worst setup slack at the period, the critical path's
data arrival + setup (`min_period_ps` = period - worst slack), and the worst
hold slack. The ORFS image is `ORFS_IMAGE` (default the one circt-abc pins);
`OPENSTA=<binary>` runs a local OpenSTA instead.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
IMAGE = os.environ.get("ORFS_IMAGE", "openroad/orfs:26Q3-277-gf9ec54a6d")
STA_BIN = "/OpenROAD-flow-scripts/tools/install/OpenROAD/bin/sta"


def _unit_ps(lib: Path) -> float:
    m = re.search(r'time_unit\s*:\s*"?([0-9.]*)\s*([pnu]?s)"?', Path(lib).read_text(errors="ignore")[:200000])
    if not m:
        return 1000.0
    k = float(m.group(1) or 1)
    return k * {"ps": 1, "ns": 1000, "us": 1e6, "s": 1e12}[m.group(2)]


def time_block(netlist: Path, top: str, clock: str | None, period_ps: float,
               libs, out: Path, yosys: str, io_ps: tuple = (0.0, 0.0)) -> dict:
    """io_ps: (input delay, output delay) in ps, relative to the clock."""
    out.mkdir(parents=True, exist_ok=True)
    libs = [Path(l).resolve() for l in libs]
    flat = out / "sta_netlist.v"
    lib_reads = " ".join(f"read_liberty -lib -ignore_miss_dir {l};" for l in libs)
    subprocess.run([yosys, "-q", "-p",
                    f"{lib_reads} read_verilog -sv {netlist}; hierarchy -top {top}; "
                    f"flatten; opt_clean -purge; write_verilog -noattr -noexpr {flat}"],
                   check=True)
    unit = _unit_ps(libs[0])
    per = period_ps / unit
    din, dout = io_ps[0] / unit, io_ps[1] / unit
    sdc = out / "sta.sdc"
    if clock:
        sdc.write_text(
            f"create_clock -name clk -period {per} [get_ports {{{clock}}}]\n"
            f"set_input_delay {din} -clock clk [delete_from_list [all_inputs] [get_ports {{{clock}}}]]\n"
            f"set_output_delay {dout} -clock clk [all_outputs]\n")
    else:
        sdc.write_text(f"create_clock -name clk -period {per}\n"
                       f"set_input_delay {din} -clock clk [all_inputs]\n"
                       f"set_output_delay {dout} -clock clk [all_outputs]\n")
    tcl = out / "sta.tcl"
    tcl.write_text("".join(f"read_liberty {l}\n" for l in libs) +
                   f"read_verilog {flat}\nlink_design {top}\nread_sdc {sdc}\n"
                   "puts \"WNS [sta::worst_slack_cmd max]\"\n"
                   "puts \"WHS [sta::worst_slack_cmd min]\"\n"
                   "report_checks -path_delay max -digits 4 -fields {fanout}\n"
                   "report_checks -path_delay min -digits 4\n")
    local = os.environ.get("OPENSTA")
    if local:
        cmd = [local, "-no_init", "-no_splash", "-exit", str(tcl)]
    else:
        mounts = {str(out.resolve())} | {str(Path(l).resolve().parent) for l in libs}
        ms = sorted(mounts)
        ms = [m for m in ms if not any(m != o and m.startswith(o + "/") for o in ms)]
        cmd = ["docker", "run", "--rm", "-u", f"{os.getuid()}:{os.getgid()}", "-e", "HOME=/tmp",
               *[a for m in ms for a in ("-v", f"{m}:{m}")], IMAGE,
               STA_BIN, "-no_init", "-no_splash", "-exit", str(tcl)]
    p = subprocess.run(cmd, capture_output=True, text=True)
    log = p.stdout + p.stderr
    (out / "sta.log").write_text(log)
    if p.returncode != 0 or "Error" in log:
        raise RuntimeError(f"OpenSTA failed, see {out / 'sta.log'}:\n{log[-2000:]}")
    # worst_slack_cmd answers in seconds (SI), whatever the liberty's unit
    wns = float(re.search(r"^WNS (\S+)", log, re.M).group(1)) * 1e12
    whs = float(re.search(r"^WHS (\S+)", log, re.M).group(1)) * 1e12
    res = {"period_ps": period_ps, "input_delay_ps": io_ps[0], "output_delay_ps": io_ps[1],
           "wns_ps": round(wns, 2),
           "min_period_ps": round(period_ps - wns, 2), "whs_ps": round(whs, 2),
           "sta_log": str(out / "sta.log")}
    sp = re.search(r"Startpoint: (\S+)", log)
    ep = re.search(r"Endpoint: (\S+)", log)
    if sp and ep:
        res["critical_path"] = f"{sp.group(1)} -> {ep.group(1)}"
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("netlist", type=Path)
    ap.add_argument("top")
    ap.add_argument("clock")
    ap.add_argument("period_ps", type=float)
    ap.add_argument("libs", nargs="+", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    a = ap.parse_args()
    from run_ip import YOSYS
    r = time_block(a.netlist, a.top, None if a.clock == "-" else a.clock,
                   a.period_ps, [p.resolve() for p in a.libs], a.out, str(YOSYS))
    print(json.dumps(r, indent=2))


if __name__ == "__main__":
    main()
