"""Random-simulation testbenches, generated from a module's port list.

Two shapes:
  compare(gold, gate): drive both with the same random inputs and flag any
      output bit where gold is 0/1 and gate differs (gold X/Z is a don't
      care: unreset memory, data_out of an empty FIFO, ...).
  check_ok(chk): drive a *_chk module and require ok == 1 every vector.

Sequential designs get a clock, an active-low reset held for the first
cycles and pulsed rarely afterwards, and per-port biases from the manifest
(probability that a 1-bit input is 1).
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
from pathlib import Path

from run_ip import YOSYS

# Icarus Verilog: IVERILOG_BIN (its bin directory), else iverilog on PATH
IVERILOG_BIN = Path(os.environ.get("IVERILOG_BIN") or Path(shutil.which("iverilog") or "iverilog").parent)


def ports(top: str, files, params: dict) -> list[tuple[str, str, int]]:
    """[(name, 'input'|'output', width)] in declaration order, via Yosys."""
    g = " ".join(f"-G {k}={v}" for k, v in params.items())
    p = subprocess.run(
        [str(YOSYS), "-q", "-p",
         f"read_slang -D SYNTHESIS --top {top} {g} {' '.join(map(str, files))}; "
         f"hierarchy -top {top}; write_json /dev/stdout"],
        capture_output=True, text=True, check=True)
    js = json.loads(p.stdout[p.stdout.index("{"):])
    mod = next(m for n, m in js["modules"].items() if m.get("attributes", {}).get("top"))
    return [(n, d["direction"], len(d["bits"])) for n, d in mod["ports"].items()]


def _param_str(params: dict) -> str:
    return "#(" + ", ".join(f".{k}({v})" for k, v in params.items()) + ")" if params else ""


def _drive(pl, clocks, resets, tie_high, tie_low, bias, settle):
    """Random input assignments. Resets are held low for the first `settle`
    steps, then pulsed rarely."""
    lines = []
    for n, d, w in pl:
        if d != "input" or n in clocks:
            continue
        if n in resets:
            lines.append(f"      {n} = (cyc < {settle}) ? 1'b0 : (($urandom % {16 * settle}) != 0);")
        elif n in tie_high:
            lines.append(f"      {n} = {{{w}{{1'b1}}}};")
        elif n in tie_low:
            lines.append(f"      {n} = {{{w}{{1'b0}}}};")
        elif w == 1 and n in bias:
            lines.append(f"      {n} = ($urandom % 1000) < {int(bias[n] * 1000)};")
        else:
            # corner-heavy: 1 in 8 vectors is all-zeros / all-ones / random
            lines.append(
                f"      case ($urandom % 8) 0: {n} = 0; 1: {n} = ~0; "
                f"default: {n} = {{{(w + 31) // 32}{{$urandom}}}}; endcase")
    return "\n".join(lines)


def _decls(pl, suffixes=("",)):
    out = []
    for n, d, w in pl:
        rng = f"[{w - 1}:0] "   # always a vector: the checks bit-select
        if d == "input":
            out.append(f"  reg {rng}{n};")
        else:
            for s in suffixes:
                out.append(f"  wire {rng}{n}{s};")
    return "\n".join(out)


def _conns(pl, suffix):
    return ", ".join(f".{n}({n}{suffix if d == 'output' else ''})" for n, d, w in pl)


def compare_tb(pl, gold: str, gold_params: dict, gate: str, gate_params: dict,
               clock=None, reset=None, tie_high=(), bias=None, dont_care=None,
               vectors=4000, clocks=None, resets=None, tie_low=(), edge_offset=0) -> str:
    """dont_care: {output: gold_output_that_masks_it_when_1}.

    One clock: inputs change and outputs are compared at each falling edge
    (edge_offset ns after it, for a design with falling-edge flops, which
    would race the input change); while a reset is asserted they are also
    compared 1 ns after the inputs change, before the rising edge, where an
    asynchronous reset has acted and a synchronous one has not.
    Several clocks ({port: half period ns}, integers): the clocks toggle on
    whole nanoseconds and the testbench steps every 1 ns at a half-ns offset,
    so inputs never change and outputs are never sampled on an edge."""
    bias, dont_care = bias or {}, dont_care or {}
    clocks = dict(clocks or ({clock: 5} if clock else {}))
    resets = list(resets or ([reset] if reset else []))
    checks = []
    for n, d, w in pl:
        if d != "output":
            continue
        # dont_care value "flag" masks while gold flag==1; "!flag" while it is 0
        dc = dont_care.get(n)
        guard = ("" if dc is None else
                 f"{dc[1:]}_g[0] && " if dc.startswith("!") else f"!{dc}_g[0] && ")
        checks.append(
            f"      for (k = 0; k < {w}; k = k + 1)\n"
            f"        if ({guard}({n}_g[k] === 1'b0 || {n}_g[k] === 1'b1) && {n}_g[k] !== {n}_t[k]) begin\n"
            f"          if (errors < 10) $display(\"MISMATCH cyc=%0d {n}[%0d] gold=%b gate=%b\", cyc, k, {n}_g, {n}_t);\n"
            f"          errors = errors + 1;\n        end")
    gen = "".join(f"  initial {c} = 0;\n  always #{h} {c} = ~{c};\n" for c, h in clocks.items())
    mid = ""
    if len(clocks) > 1:
        step, start = "#1;", "#0.5;"
        settle = 4 * max(clocks.values()) + 4      # several edges of the slowest clock
    elif clocks:
        c, h = next(iter(clocks.items()))
        assert 0 <= edge_offset < h - 1, "edge_offset must leave 1 ns before the rising edge"
        step, start = f"@(negedge {c});" + (f" #{edge_offset};" if edge_offset else ""), ""
        settle = 3
        if resets:
            in_reset = " || ".join(f"!{r}" for r in resets)
            mid = (f"      #1;\n      if (cyc >= {settle} && ({in_reset})) begin\n"
                   f"{chr(10).join(checks)}\n      end\n")
    else:
        # no clock: still hold any (async) reset for a few steps
        step, start, settle = "#5;", "", (3 if resets else 0)
    return f"""`timescale 1ns/1ps
module tb;
{_decls(pl, ("_g", "_t"))}
  integer cyc, errors, k;
  {gold} {_param_str(gold_params)} u_gold ({_conns(pl, "_g")});
  {gate} {_param_str(gate_params)} u_gate ({_conns(pl, "_t")});
{gen}  initial begin
    errors = 0;
    {start}
    for (cyc = 0; cyc < {vectors}; cyc = cyc + 1) begin
{_drive(pl, clocks, resets, set(tie_high), set(tie_low), bias, settle)}
{mid}      {step}
      if (cyc >= {settle}) begin
{chr(10).join(checks)}
      end
    end
    if (errors == 0) $display("SIM PASS %0d vectors", {vectors});
    else $display("SIM FAIL %0d mismatches", errors);
    $finish;
  end
endmodule
"""


def check_ok_tb(pl, chk: str, params: dict, vectors=4000) -> str:
    return f"""`timescale 1ns/1ps
module tb;
{_decls(pl)}
  integer cyc, errors;
  {chk} {_param_str(params)} u_chk ({_conns(pl, "")});
  initial begin
    errors = 0;
    for (cyc = 0; cyc < {vectors}; cyc = cyc + 1) begin
{_drive(pl, {}, [], set(), set(), {}, 0)}
      #5;
      if (ok !== 1'b1) begin
        if (errors < 10) $display("SPEC FAIL vector %0d", cyc);
        errors = errors + 1;
      end
    end
    if (errors == 0) $display("SIM PASS %0d vectors", {vectors});
    else $display("SIM FAIL %0d mismatches", errors);
    $finish;
  end
endmodule
"""


def run(tb_text: str, files, workdir: Path, name="tb", timeout=3600) -> tuple[bool, str]:
    workdir.mkdir(parents=True, exist_ok=True)
    tbf = workdir / f"{name}.sv"
    tbf.write_text(tb_text)
    vvp = workdir / f"{name}.vvp"
    c = subprocess.run([str(IVERILOG_BIN / "iverilog"), "-g2012", "-DSYNTHESIS", "-s", "tb",
                        "-o", str(vvp), str(tbf), *map(str, files)],
                       capture_output=True, text=True)
    if c.returncode != 0:
        (workdir / f"{name}.log").write_text(c.stdout + c.stderr)
        return False, "COMPILE ERROR: " + (c.stdout + c.stderr)[-1500:]
    r = subprocess.run([str(IVERILOG_BIN / "vvp"), "-n", str(vvp)],
                       capture_output=True, text=True, timeout=timeout)
    (workdir / f"{name}.log").write_text(r.stdout + r.stderr)
    return ("SIM PASS" in r.stdout), r.stdout[-1500:]


def cell_models(lib: Path, cache_dir: Path, randinit: bool = False) -> Path:
    """Behavioural Verilog for every liberty cell (Yosys read_liberty).

    randinit=True starts every state element at a random value instead of X,
    as silicon does. Gate-level logic is X-pessimistic (an optimised reset
    path can keep X alive where a 0/1 start would resolve), so that variant
    is the gate-level verdict; a missing or broken reset still shows up as a
    mismatch, because the random start differs from the reset value."""
    out = cache_dir / f"{lib.stem}_cells{'_randinit' if randinit else ''}.v"
    if not out.exists() or out.stat().st_mtime < lib.stat().st_mtime:
        cache_dir.mkdir(parents=True, exist_ok=True)
        # written under a private name and renamed: parallel jobs share the cache
        tmp = out.with_suffix(f".{os.getpid()}.tmp")
        subprocess.run([str(YOSYS), "-q", "-p",
                        f"read_liberty -ignore_miss_func {lib}; write_verilog -noattr {tmp}"],
                       check=True)
        if randinit:
            text = re.sub(r"^(\s*)reg (\w+);", r"\1reg \2 = $urandom;", tmp.read_text(), flags=re.M)
            tmp.write_text(text)
        os.replace(tmp, out)
    return out


def renamed_netlist(netlist: Path, top: str, new_top: str, out: Path) -> Path:
    text = netlist.read_text()
    text = re.sub(rf"^module {re.escape(top)}\s*\(", f"module {new_top}(", text, flags=re.M)
    out.write_text(text)
    return out
