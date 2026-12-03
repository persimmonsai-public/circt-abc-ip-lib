"""Spec hook for the multi-cycle (_seq) datapath blocks (doc/families/dp.md).

seq_spec(ip, params, out_dir) is the built-in sequential spec check
(implementation vs. tests/spec/dp_ref.v <ip>_ref by random simulation) with
two additions:

  - input_mode = 0 configurations get "sticky" operands: every multi-bit
    input changes only on 1 cycle in 12. With input_mode = 0 the operands
    must stay stable for the whole operation, so fully random operands
    would leave nearly every result undefined (X in the reference model)
    and the comparison would prove little.
  - coverage: the testbench counts the cycles on which complete = 1 and
    the reference model's result outputs are fully defined. Fewer than
    vectors / 50 such cycles is reported as FAIL (a vacuous comparison).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

FLOW = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(FLOW))

import tb  # noqa: E402
from manifest import clocks, entry, resets, rtl_files, sim_timeout, spec_files  # noqa: E402


def _kw(m: dict) -> dict:
    return dict(clocks=clocks(m), resets=resets(m), tie_high=m.get("tie_high", ()),
                tie_low=m.get("tie_low", ()), bias=m.get("bias"),
                dont_care=m.get("dont_care"), edge_offset=m.get("edge_offset", 0),
                vectors=m.get("vectors", 20000))


def seq_spec(ip: str, params: dict, out: Path) -> dict:
    m = entry(ip)
    kw = _kw(m)
    files = rtl_files(ip)
    pl = tb.ports(ip, files, params)
    text = tb.compare_tb(pl, f"{ip}_ref", params, ip, params, **kw)
    skip = set(kw["clocks"]) | set(kw["resets"])
    if params.get("input_mode", 1) == 0:
        for n, d, w in pl:
            if d == "input" and w > 1 and n not in skip:
                text, k = re.subn(rf"^(\s*)(case \(\$urandom % 8\) 0: {n} = )",
                                  r"\1if (cyc < 4 || ($urandom % 12) == 0) \2", text, flags=re.M)
                assert k == 1, n
    results = [n for n, d, w in pl if d == "output" and n != "complete"]
    cond = " && ".join(f"(^{n}_g) !== 1'bx" for n in results)
    text = text.replace("integer cyc, errors, k;", "integer cyc, errors, k, defined;", 1)
    text = text.replace("errors = 0;", "errors = 0; defined = 0;", 1)
    text = re.sub(r"^(\s*if \(cyc >= \d+\) begin\n)",
                  rf"\1        if (complete_g[0] === 1'b1 && {cond}) defined = defined + 1;\n",
                  text, count=1, flags=re.M)
    text = text.replace('    if (errors == 0) $display("SIM PASS',
                        '    $display("DEFINED %0d", defined);\n    if (errors == 0) $display("SIM PASS', 1)
    ok, txt = tb.run(text, [*files, *spec_files(ip)], out, "spec_tb", timeout=sim_timeout(ip, 3600))
    log = (out / "spec_tb.log").read_text() if (out / "spec_tb.log").exists() else txt
    dm = re.search(r"DEFINED (\d+)", log)
    defined = int(dm.group(1)) if dm else 0
    res = {"spec": "SIM_PASS" if ok else "FAIL", "defined_results": defined}
    if ok and defined < kw["vectors"] // 50:
        res.update(spec="FAIL", detail=f"vacuous: only {defined} cycles with a defined result")
    elif not ok:
        res["detail"] = txt
    return res
