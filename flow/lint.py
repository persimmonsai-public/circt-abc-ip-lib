#!/usr/bin/env python3
"""Pre-regression checks for new or changed blocks (doc/adding-blocks.md).

    python3 flow/lint.py DW_foo CW_foo ...    # elaborate every manifest config
    python3 flow/lint.py --controls           # planted-bug anchors and params

Elaboration, per block and manifest configuration:
  - Icarus (-g2005-sv) compiles the block with those parameters;
  - Icarus compiles its spec checker / reference model (<ip>_chk or
    <ip>_ref, when the manifest's spec files define one);
  - Verilator --lint-only -Wall, minus the warnings the library accepts
    (widths, unused signals/params, ascending ranges, unoptimizable flat
    nets, file names);
  - circt-verilog parses it (CIRCT_VERILOG, default the circt-abc build;
    skipped with a note if the binary is missing).
A block that is not in the manifest (a generated ChipWare wrapper) is
checked once at its defaults.

--controls: every planted bug in tests/controls.d/*.yaml must name a block
in the manifest, use one of its manifest configurations, and have an `old`
text that occurs exactly once in its file (rtl/dw/<file>, or rtl/cw/ for
"cw/<file>").

Exit status 1 on any failure. Nothing here replaces flow/regress.py and
flow/controls.py; it only catches what would make them fail to start.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIB = HERE.parent
sys.path.insert(0, str(HERE))
from manifest import MANIFEST, entry, rtl_files, spec_files  # noqa: E402

IVERILOG = os.environ.get("IVERILOG") or shutil.which("iverilog") or "iverilog"
CIRCT_VERILOG = os.environ.get(
    "CIRCT_VERILOG", str(LIB.parent / "circt-abc" / "third_party" / "circt" / "build" / "bin" / "circt-verilog"))
VERILATOR_WAIVE = ["-Wno-DECLFILENAME", "-Wno-UNUSEDPARAM", "-Wno-UNUSEDSIGNAL", "-Wno-PINCONNECTEMPTY",
                   "-Wno-ASCRANGE", "-Wno-WIDTH", "-Wno-UNOPTFLAT"]


def _run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def lint(ips) -> int:
    bad = 0
    if not os.path.exists(CIRCT_VERILOG):
        print(f"note: {CIRCT_VERILOG} not found, circt-verilog parse skipped (set CIRCT_VERILOG)")
    for ip in ips:
        m = entry(ip)
        files = [str(f) for f in rtl_files(ip)]
        ref = f"{ip}_chk" if m["kind"] == "comb" else f"{ip}_ref"
        sf = [str(f) for f in spec_files(ip)] if ip in MANIFEST else []
        has_ref = bool(sf) and any(f"module {ref}" in Path(f).read_text() for f in sf)
        for p in m["configs"]:
            tag = f"{ip} {p}"
            g = [f"-G{k}={v}" for k, v in p.items()]
            with tempfile.TemporaryDirectory() as d:
                steps = [("iverilog", [IVERILOG, "-g2005-sv", "-o", f"{d}/a", "-s", ip,
                                       *[f"-P{ip}.{k}={v}" for k, v in p.items()], *files])]
                if has_ref:
                    steps.append(("reference", [IVERILOG, "-g2005-sv", "-o", f"{d}/b", "-s", ref,
                                                *[f"-P{ref}.{k}={v}" for k, v in p.items()], *sf, *files]))
                steps.append(("verilator", ["verilator", "--lint-only", "-Wall", *VERILATOR_WAIVE,
                                            "--top-module", ip, *g, *files]))
                if os.path.exists(CIRCT_VERILOG):
                    steps.append(("circt-verilog", [CIRCT_VERILOG, "--top", ip, *g, *files, "-o", f"{d}/c.mlir"]))
                for what, cmd in steps:
                    rc, out = _run(cmd)
                    if rc:
                        bad += 1
                        print(f"FAIL {what}: {tag}\n{out[:1500]}")
                        break
                else:
                    print(f"ok   {tag}")
    return bad


def controls() -> int:
    import yaml
    bad = n = 0
    for f in sorted((LIB / "tests" / "controls.d").glob("*.yaml")):
        for b in yaml.safe_load(f.read_text()) or []:
            n += 1
            src = (LIB / "rtl" / "cw" / b["file"][3:]) if b["file"].startswith("cw/") else (LIB / "rtl" / "dw" / b["file"])
            why = []
            if not src.exists():
                why.append(f"no file {src}")
            elif src.read_text().count(b["old"]) != 1:
                why.append(f"anchor occurs {src.read_text().count(b['old'])} times")
            if b["ip"] not in MANIFEST:
                why.append("block not in the manifest")
            elif b["params"] not in MANIFEST[b["ip"]]["configs"]:
                why.append("params are not a manifest configuration")
            if why:
                bad += 1
                print(f"FAIL {f.name}: {b['ip']}: {'; '.join(why)}: {b['old'][:60]!r}")
    print(f"{n} planted bugs checked, {bad} problems")
    return bad


if __name__ == "__main__":
    if sys.argv[1:] == ["--controls"]:
        sys.exit(1 if controls() else 0)
    if not sys.argv[1:]:
        sys.exit(__doc__)
    sys.exit(1 if lint(sys.argv[1:]) else 0)
