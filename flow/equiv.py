#!/usr/bin/env python3
"""Formal equivalence: an IP's RTL against its circt-abc netlist.

Two engines, chosen by whether the netlist holds any flip-flop:

  combinational  miter -equiv + SAT over all inputs. A complete proof.
  sequential     equiv_make/equiv_simple/equiv_induct (the recipe of
                 circt-abc's run_equivalence_check.sh). The flow does not
                 retime or re-encode state, so registers correspond
                 one-to-one and induction closes. If it does not, a bounded
                 miter (-seq N from reset) is run and reported as BOUNDED,
                 never as PASS.

Cell behaviour comes from the liberty `function`/`ff` groups
(read_liberty without -lib), so the gate side is the real cell logic.
"""
from __future__ import annotations

import re
import subprocess
from pathlib import Path

from run_ip import YOSYS


def _yosys(script: str, log: Path, timeout: int = 300) -> tuple[int, str]:
    # TimeoutExpired propagates: the caller falls back to simulation.
    p = subprocess.run([str(YOSYS), "-p", script], capture_output=True, text=True,
                       timeout=timeout)
    log.write_text(script + "\n\n" + p.stdout + p.stderr)
    return p.returncode, p.stdout + p.stderr


def _fail_kind(txt: str) -> str:
    """FAIL only for a real counterexample; a tool error is not a verdict."""
    return "FAIL" if "model found: FAIL" in txt else "ERROR"


def _read_both(top, rtl_files, params, netlist, lib) -> str:
    g = " ".join(f"-G {k}={v}" for k, v in params.items())
    return (
        f"read_slang -D SYNTHESIS --top {top} {g} {' '.join(map(str, rtl_files))}\n"
        f"hierarchy -top {top}\nproc\nmemory\nflatten\nrename {top} gold\ndesign -stash gold\n"
        f"read_liberty -ignore_miss_func {lib}\n"
        f"read_verilog -sv {netlist}\nhierarchy -top {top}\nflatten\n"
        f"rename {top} gate\ndesign -stash gate\n"
        f"design -copy-from gold -as gold gold\ndesign -copy-from gate -as gate gate\n"
    )


def check(top, rtl_files, params, netlist, lib, out: Path, seq_depth: int = 8,
          sequential: bool | None = None) -> str:
    """Returns 'PASS', 'BOUNDED(<n>)' or 'FAIL'."""
    if sequential is None:
        text = Path(netlist).read_text()
        sequential = bool(re.search(r"\b(?:sky130_fd_sc_hd__df|sky130_fd_sc_hd__ed|DFF|SDFF)\w*\s+\w+\s*\(", text))
    base = _read_both(top, rtl_files, params, netlist, lib)
    if not sequential:
        rc, txt = _yosys(base + (
            "miter -equiv -flatten -make_assert -ignore_gold_x gold gate miter\n"
            "hierarchy -top miter\nsat -verify -prove-asserts -show-ports -enable_undef -set-def-inputs miter\n"),
            out / "equiv.log")
        return "PASS" if rc == 0 and "SUCCESS" in txt else _fail_kind(txt)
    rc, txt = _yosys(base + (
        "async2sync\nequiv_make gold gate equiv\nhierarchy -top equiv\n"
        "equiv_simple -seq 4\nequiv_induct -seq 4\nequiv_status -assert equiv\n"),
        out / "equiv.log")
    if rc == 0:
        return "PASS"
    # Induction did not close: fall back to a bounded check from reset
    # (all registers zero-initialised on both sides, the reset state of
    # every block in this library).
    rc, txt = _yosys(base + (
        "async2sync\nmiter -equiv -flatten -make_assert gold gate miter\n"
        "hierarchy -top miter\n"
        f"sat -verify -prove-asserts -set-init-zero -seq {seq_depth} miter\n"),
        out / "equiv_bmc.log")
    return f"BOUNDED({seq_depth})" if rc == 0 else _fail_kind(txt)
