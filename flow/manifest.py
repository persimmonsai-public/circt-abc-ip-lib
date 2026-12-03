"""The test manifest: tests/manifest.yaml plus every tests/manifest.d/*.yaml
fragment (one per block family, so families can be added independently).

Entry keys (all optional except kind/configs):
  kind        comb | seq
  configs     list of parameter dicts
  sim_only    configs too wide for SAT (spec and netlist checks simulate)
  category    grouping for the docs
  spec_files  spec sources, relative to tests/spec/ (default: comb_chk.v for
              comb, seq_ref.v for seq); the checker is <name>_chk (comb) or
              the reference model <name>_ref (seq)
  spec_hook   "module:function" in flow/hooks/ replacing the built-in spec
              check: function(ip, params, out_dir) -> {"spec": ..., ...}
  clock       clock port (seq). For several clocks: clocks: {clk_a: 10, clk_b: 7}
              (port -> half period in ns)
  reset       active-low reset port; resets: [..] for several
  tie_high    inputs held at 1;  tie_low: inputs held at 0
  bias        {port: probability of 1} for 1-bit inputs
  dont_care   {output: gold output that masks it when 1, or "!flag": when 0}
  edge_offset one clock: change inputs this many ns after the falling edge
              (default 0), for falling-edge flops that would race them
  vectors     random-simulation length (default 20000 seq / 4000 comb)
  bmc_depth   bounded-proof depth for the netlist check (default 8)
  spec_sim    simulator of a spec hook's vector-file testbench (flow/vecsim.py):
              verilator (default when installed) or icarus (four-state)
  sim_timeout seconds each simulation of the block may run: the spec check's and
              the gate-level one's (default 7200 for a spec hook's own simulation,
              3600 for the others). For blocks whose large configurations simulate
              for hours (binary32 transcendental functions); a run past it is an
              error, not a result
"""
from __future__ import annotations

import os
import re
from pathlib import Path

import yaml

LIBROOT = Path(__file__).resolve().parent.parent
TESTS = LIBROOT / "tests"
SPEC = TESTS / "spec"
# CIP_RTL_DIR / CIP_CW_DIR point the DW / CW sources elsewhere
# (flow/controls.py plants bugs in a copy).
DW_DIR = Path(os.environ.get("CIP_RTL_DIR", LIBROOT / "rtl" / "dw"))
CW_DIR = Path(os.environ.get("CIP_CW_DIR", LIBROOT / "rtl" / "cw"))


def load() -> tuple[dict, bool]:
    """(entries, chipware_smoke_enabled)."""
    m = yaml.safe_load((TESTS / "manifest.yaml").read_text()) or {}
    for frag in sorted((TESTS / "manifest.d").glob("*.yaml")):
        part = yaml.safe_load(frag.read_text()) or {}
        dup = set(part) & set(m)
        if dup:
            raise SystemExit(f"{frag}: duplicate manifest entries {sorted(dup)}")
        m.update(part)
    cw = m.pop("chipware", None) == "all"
    return m, cw


MANIFEST, CHIPWARE = load()

# Library blocks and internal helpers (cip_*, which carry no vendor name).
_INST = re.compile(r"^\s*((?:DW|CW|cip_)\w*)\s+(?:#|\w+\s*\()", re.M)


def _src(name: str) -> Path:
    if name.startswith("CW_"):
        return CW_DIR / f"{name}.v"
    return DW_DIR / f"{name}.v"


def rtl_files(ip: str) -> list[Path]:
    """The block's own file, then every library block it instantiates
    (transitively, each once)."""
    out, todo, seen = [], [ip], set()
    while todo:
        n = todo.pop(0)
        if n in seen:
            continue
        seen.add(n)
        f = _src(n)
        if not f.exists():
            continue  # a name that only looked like a library block
        out.append(f)
        todo += [d for d in _INST.findall(f.read_text()) if d != n]
    return out


def entry(ip: str) -> dict:
    """Wrapper smoke jobs inherit kind/clock/reset from the wrapped block."""
    if ip in MANIFEST:
        return MANIFEST[ip]
    files = rtl_files(ip)
    inner = next((f.stem for f in files[1:] if f.stem in MANIFEST), None)
    if inner is None:
        raise KeyError(f"{ip}: not in the manifest and wraps no manifest block")
    return {**MANIFEST[inner], "configs": [{}], "sim_only": [], "spec_hook": None}


def spec_files(ip: str) -> list[Path]:
    m = entry(ip)
    default = ["comb_chk.v"] if m["kind"] == "comb" else ["seq_ref.v"]
    return [SPEC / f for f in m.get("spec_files", default)]


def sim_timeout(ip: str, default: int) -> int:
    """The block's `sim_timeout` (seconds), else `default`."""
    t = entry(ip).get("sim_timeout")
    if t is None:
        return default
    if not isinstance(t, int) or isinstance(t, bool) or t <= 0:
        raise ValueError(f"{ip}: sim_timeout must be a positive number of seconds, got {t!r}")
    return t


def is_sim_only(ip: str, params: dict) -> bool:
    return params in (entry(ip).get("sim_only") or [])


def clocks(m: dict) -> dict:
    """{clock port: half period ns}."""
    if m.get("clocks"):
        return dict(m["clocks"])
    return {m["clock"]: 5} if m.get("clock") else {}


def resets(m: dict) -> list:
    return list(m.get("resets") or ([m["reset"]] if m.get("reset") else []))
