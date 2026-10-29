#!/usr/bin/env python3
"""Negative controls: show that every check in the regression can fail.

A check that has never failed proves nothing. This plants known bugs and
requires each to be caught:

  spec controls   -- a one-line bug in a copy of the RTL; the spec check
                     (SAT proof or reference-model simulation) must FAIL.
  netlist control -- one gate in a synthesized netlist swapped for another
                     with the same pins; the netlist check must FAIL.

    controls.py [--only IP,IP]   (needs results/ from a regression run)
    controls.py --spec-only      (the spec controls only: no netlists needed)
Writes results/controls.md. Exit status is non-zero if any bug escaped.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIBROOT = HERE.parent
WORK = LIBROOT / "results" / "controls"

# (block, params, file, old text, new text, what the bug is)
SPEC_BUGS = [
    ("DW01_add", {"width": 8}, "DW01_add.v", "+ {{width{1'b0}}, CI}", "", "carry-in ignored"),
    ("DW01_cmp2", {"width": 8}, "DW01_cmp2.v", "lt | (LEQ & (A == B))", "lt | (A == B)", "LEQ ignored"),
    ("DW01_satrnd", {"width": 16, "msb_out": 11, "lsb_out": 4}, "DW01_satrnd.v",
     "(rnd & din[", "(1'b0 & din[", "rounding disabled"),
    ("DW_div", {"a_width": 8, "b_width": 4, "tc_mode": 1, "rem_mode": 0}, "DW_div.v",
     "(a_neg != b_neg)) ? (rem_s + b)", "(a_neg != b_neg)) ? (rem_s - b)", "wrong modulus fix-up"),
    ("DW_sqrt", {"width": 8, "tc_mode": 0}, "DW_sqrt.v", "{q[i], 2'b01}", "{q[i], 2'b11}",
     "wrong trial subtrahend"),
    ("DW_lzd", {"a_width": 12}, "DW_lzd.v", "e = {EW{1'b1}};", "e = {EW{1'b0}};", "all-zero encoding"),
    ("DW02_tree", {"num_inputs": 4, "input_width": 8}, "DW02_tree.v", "assign c[i] = maj << 1;",
     "assign c[i] = maj << 2;", "carry weight"),
    ("DW_minmax", {"width": 8, "num_inputs": 4}, "DW_minmax.v", "(a[i*width +: width] > v)",
     "(a[i*width +: width] >= v)", "tie goes to the highest index"),
    ("DW03_updn_ctr", {"width": 8}, "DW03_updn_ctr.v", "else if (!load) cnt <= data;",
     "else if (load) cnt <= data;", "load polarity"),
    ("DW_fifo_s1_sf", {"width": 8, "depth": 4, "ae_level": 1, "af_level": 1, "err_mode": 0, "rst_mode": 0},
     "DW_fifo_s1_sf.v", "(cnt >= depth - af_level)", "(cnt > depth - af_level)", "almost_full off by one"),
    ("DW_ram_r_w_s_dff", {"data_width": 8, "depth": 8, "rst_mode": 0}, "DW_ram_r_w_s_dff.v",
     "wire we = !cs_n && !wr_n", "wire we = !wr_n", "chip select ignored"),
]

def _fragments():
    """Per-family planted bugs: tests/controls.d/*.yaml, a list of
    {ip, params, file, old, new, what} (file relative to rtl/dw, or
    "cw/<name>.v" for a native ChipWare block in rtl/cw)."""
    import yaml
    out = []
    for f in sorted((LIBROOT / "tests" / "controls.d").glob("*.yaml")):
        for b in yaml.safe_load(f.read_text()) or []:
            out.append((b["ip"], b["params"], b["file"], b["old"], b["new"], b["what"]))
    return out


SPEC_BUGS += _fragments()

# (block, config dir): one gate is swapped for a different function with the
# same pins. Synthesis is not deterministic, so the first swap whose cell is
# present in this netlist instance is used.
NETLIST_BUGS = [
    ("DW01_add", "width32"),
    ("DW_div", "a_width8_b_width8_tc_mode1_rem_mode1"),
    ("DW03_updn_ctr", "width8"),
    ("DW_fifo_s1_sf", "width8_depth4_ae_level1_af_level1_err_mode0_rst_mode0"),
]
SWAPS = [(f"sky130_fd_sc_hd__{a} ", f"sky130_fd_sc_hd__{b} ") for a, b in [
    ("nand2_1", "nor2_1"), ("nor2_1", "nand2_1"), ("nand3_1", "nor3_1"),
    ("a21oi_1", "o21ai_1"), ("o21ai_0", "a21oi_1"), ("and2_0", "or2_0"),
    ("and2_1", "or2_1"), ("xnor2_1", "nor2_1"), ("maj3_1", "or3_1")]]   # (xor2/xnor2 differ in output pin name: X vs Y)


def run_job(args, out, env=None):
    out.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, str(HERE / "job.py"), *args, str(out)],
                   capture_output=True, text=True, cwd=HERE, env=env)
    return json.loads((out / "result.json").read_text())


def formal_controls(only) -> int:
    """--formal: every planted bug of a block with a `formal:` manifest key,
    whose params are one of its formal configurations, must make
    flow/formal.py fail at that configuration (doc/formal-plan.md). Runs in
    the formal container. Report: results/formal_controls/<blocks>/report.md."""
    sys.path.insert(0, str(HERE))
    import formal
    from manifest import MANIFEST
    # one work directory and report per --only set, so runs can go in parallel
    key = "_".join(sorted(only))[:120] if only else "all"
    work = LIBROOT / "results" / "formal_controls" / key
    shutil.rmtree(work, ignore_errors=True)
    rows, escaped = [], 0
    for n, (ip, params, f, old, new, what) in enumerate(SPEC_BUGS):
        fk, _ = formal.formal_spec(ip)
        if not fk or (only and ip not in only):
            continue
        if params not in [formal.config_params(x) for x in fk.get("configs") or MANIFEST[ip]["configs"]]:
            rows.append(f"| {ip} | {what} | params not a formal configuration | skipped |")
            continue
        rtl = work / f"rtl_{n:03d}_{ip}"
        shutil.copytree(LIBROOT / "rtl" / "dw", rtl)
        shutil.copytree(LIBROOT / "rtl" / "cw", rtl / "cw", ignore=shutil.ignore_patterns("*.py", "tables"))
        text = (rtl / f).read_text()
        assert text.count(old) == 1, f"{ip}: mutation anchor not found exactly once: {old!r}"
        (rtl / f).write_text(text.replace(old, new))
        os.environ["CIP_CW_DIR"] = str(rtl / "cw")
        v = next(iter(formal.run(ip, work / f"fv_{n:03d}", str(rtl), params).values()))
        caught = any(x.startswith("FAIL") for x in v.values())   # a counterexample, not a tool error
        escaped += not caught
        rows.append(f"| {ip} | {what} | {', '.join(f'{k} {x}' for k, x in v.items())} | "
                    f"{'caught' if caught else '**ESCAPED**'} |")
    md = ["# Formal negative controls", "",
          "Each planted bug must make the block's formal properties fail.", "",
          "| block | planted bug | formal verdict | |", "|---|---|---|---|", *rows, "",
          f"{sum(r.endswith('caught |') for r in rows)}/{len(rows)} caught."]
    work.mkdir(parents=True, exist_ok=True)
    (work / "report.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))
    return escaped


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", help="comma-separated blocks: run only their controls")
    ap.add_argument("--spec-only", action="store_true",
                    help="skip the netlist controls (they need synthesized netlists)")
    ap.add_argument("--formal", action="store_true",
                    help="check the planted bugs against the formal properties instead")
    a = ap.parse_args()
    only = set(filter(None, (a.only or "").split(",")))
    if a.formal:
        sys.exit(1 if formal_controls(only) else 0)
    shutil.rmtree(WORK, ignore_errors=True)
    rows, escaped = [], 0
    for n, (ip, params, f, old, new, what) in enumerate(SPEC_BUGS):
        if only and ip not in only:
            continue
        rtl = WORK / f"rtl_{n:03d}_{ip}"   # several bugs may target one block
        shutil.copytree(LIBROOT / "rtl" / "dw", rtl)
        shutil.copytree(LIBROOT / "rtl" / "cw", rtl / "cw", ignore=shutil.ignore_patterns("*.py", "tables"))
        text = (rtl / f).read_text()
        assert text.count(old) == 1, f"{ip}: mutation anchor not found exactly once: {old!r}"
        (rtl / f).write_text(text.replace(old, new))
        r = run_job(["spec", ip, json.dumps(params)], WORK / f"spec_{n:03d}_{ip}",
                    env={**os.environ, "CIP_RTL_DIR": str(rtl), "CIP_CW_DIR": str(rtl / "cw")})
        caught = r.get("spec") == "FAIL"
        escaped += not caught
        rows.append(f"| spec | {ip} | {what} | {r.get('spec', r.get('error', '?'))[:40]} | "
                    f"{'caught' if caught else '**ESCAPED**'} |")
    for ip, cfg in NETLIST_BUGS:
        if a.spec_only or (only and ip not in only):
            continue
        src = LIBROOT / "results" / "sky130hd" / ip / cfg
        res = json.loads((src / "result.json").read_text())
        work = WORK / f"net_{ip}"
        shutil.copytree(src, work)
        net = work / "1_synth" / f"{ip}.v"
        text = net.read_text()
        old, new = next((o, n) for o, n in SWAPS if o in text)
        net.write_text(text.replace(old, new, 1))
        sys.path.insert(0, str(HERE))
        import job  # noqa: E402
        import tb as tbm  # noqa: E402
        import equiv  # noqa: E402
        lib = LIBROOT / "tech" / "sky130hd" / "sky130hd_tt.lib"
        files, p = job.rtl_files(ip), res["params"]
        m = job.manifest_entry(ip)
        v = equiv.check(ip, files, p, net, lib, work, sequential=(m["kind"] == "seq"))
        gate = tbm.renamed_netlist(net, ip, f"{ip}__gate", work / "gate.v")
        cells = tbm.cell_models(lib, LIBROOT / "results" / ".cells", randinit=True)
        text = tbm.compare_tb(tbm.ports(ip, files, p), ip, p, f"{ip}__gate", {},
                              **job.sim_kw(m))
        ok, _ = tbm.run(text, [*files, cells, gate], work, "gate_tb")
        caught = v == "FAIL" and not ok
        escaped += not caught
        rows.append(f"| netlist | {ip} | one {old.strip()} -> {new.strip()} | "
                    f"formal {v}, sim {'PASS' if ok else 'FAIL'} | "
                    f"{'caught' if caught else '**ESCAPED**'} |")
    md = ["# Negative controls", "",
          "Each row plants one bug; every check must report it.", "",
          "| check | block | planted bug | verdict | |", "|---|---|---|---|---|", *rows, "",
          f"{len(rows) - escaped}/{len(rows)} caught."]
    (LIBROOT / "results" / "controls.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))
    sys.exit(1 if escaped else 0)


if __name__ == "__main__":
    main()
