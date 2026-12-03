"""Spec hook for the memory / FIFO / clock-domain-crossing family
(tests/manifest.d/mem.yaml, `spec_hook: "mem:spec"`).

Same check as the built-in sequential spec (implementation vs. <ip>_ref,
cycle by cycle, random stimulus), with three things the generic testbench
cannot express:

  * Phased stimulus. Clocks toggle on whole nanoseconds; ordinary inputs
    change at n+0.25 ns and the inputs listed under `x_late` at n+0.75 ns.
    Outputs are compared at n+0.5 and n+0.9. Nothing changes on a clock
    edge, even for a single-clock block with negative-edge flops, and a
    write strobe (`x_late`) never moves together with the data it writes
    (the asynchronous-write RAMs).
  * Sticky inputs. `x_sticky` is {port: probability}: that (multi-bit)
    input takes a new random value with that probability per 1 ns step and
    otherwise holds, so a bus can stay stable long enough for a filter.
  * Variants. `x_variants` is a list of overrides (clocks, bias, sticky,
    tie_high, tie_low, vectors). Every configuration is checked under every variant,
    e.g. a dual-clock FIFO with the push side faster and with the pop side
    faster.
  * Coverage. `x_cover` lists gold outputs that must be seen at 1 and at 0
    (summed over the variants); the per-variant counts are reported. An
    item {output: "<python condition on the parameters>"} is only required
    where the condition holds. A FIFO check that never reached full or
    empty fails instead of passing vacuously.

Resets (`resets`) are held low for the first `x_settle` steps (default 40)
and afterwards asserted with probability `x_reset_p` (default 1/400) per
step, each time for `x_reset_len` steps (default 1; a synchronous reset
shared by two clock domains must last long enough for both clocks to see
it). `dont_care` is {output: gold mask}, a mask written "!name" masks
when that output is 0.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))

import tb  # noqa: E402
from manifest import entry, resets, rtl_files, sim_timeout, spec_files  # noqa: E402


def _param_str(params: dict) -> str:
    return "#(" + ", ".join(f".{k}({v})" for k, v in params.items()) + ")" if params else ""


def _rand(n: str, w: int) -> str:
    return (f"case ($urandom % 8) 0: {n} = 0; 1: {n} = ~0; "
            f"default: {n} = {{{(w + 31) // 32}{{$urandom}}}}; endcase")


def phased_tb(pl, gold, gate, params, clocks, rsts, tie_high=(), tie_low=(), bias=None,
              dont_care=None, late=(), cover=(), vectors=20000, settle=40,
              reset_p=1.0 / 400, reset_len=1, sticky=None) -> str:
    bias, dont_care, sticky = bias or {}, dont_care or {}, sticky or {}
    decl, early_d, late_d, checks, cov_decl, cov_upd, cov_rep = [], [], [], [], [], [], []
    for n, d, w in pl:
        if d == "input":
            decl.append(f"  reg [{w - 1}:0] {n};")
        else:
            decl.append(f"  wire [{w - 1}:0] {n}_g, {n}_t;")
    for n, d, w in pl:
        if d != "input" or n in clocks:
            continue
        if n in rsts:
            decl.append(f"  integer rlen_{n} = 0;")
            s = (f"      if (cyc < {settle}) {n} = 1'b0;\n"
                 f"      else if (rlen_{n} > 0) begin {n} = 1'b0; rlen_{n} = rlen_{n} - 1; end\n"
                 f"      else if (($urandom % 100000) < {int(reset_p * 100000)}) "
                 f"begin {n} = 1'b0; rlen_{n} = {reset_len - 1}; end\n"
                 f"      else {n} = 1'b1;")
        elif n in tie_high:
            s = f"      {n} = {{{w}{{1'b1}}}};"
        elif n in tie_low:
            s = f"      {n} = {{{w}{{1'b0}}}};"
        elif w == 1 and n in bias:
            s = f"      {n} = ($urandom % 1000) < {int(bias[n] * 1000)};"
        elif n in sticky:
            s = (f"      if (cyc == 0 || ($urandom % 100000) < {int(sticky[n] * 100000)}) "
                 f"begin {_rand(n, w)} end")
        else:
            s = "      " + _rand(n, w)
        (late_d if n in late else early_d).append(s)
    for n, d, w in pl:
        if d != "output":
            continue
        guard = ""
        if n in dont_care:
            m = dont_care[n]
            guard = (f"{m[1:]}_g[0] !== 1'b0 && " if m.startswith("!")
                     else f"{m}_g[0] !== 1'b1 && ")
        checks.append(
            f"      for (k = 0; k < {w}; k = k + 1)\n"
            f"        if ({guard}({n}_g[k] === 1'b0 || {n}_g[k] === 1'b1) && {n}_g[k] !== {n}_t[k]) begin\n"
            f"          if (errors < 10) $display(\"MISMATCH t=%0t cyc=%0d {n}[%0d] gold=%b gate=%b\", $realtime, cyc, k, {n}_g, {n}_t);\n"
            f"          errors = errors + 1;\n        end")
    for c in cover:
        cov_decl.append(f"  integer cov1_{c}, cov0_{c};")
        cov_upd.append(f"      if (cyc >= {settle}) begin if ({c}_g[0] === 1'b1) cov1_{c} = cov1_{c} + 1; "
                       f"if ({c}_g[0] === 1'b0) cov0_{c} = cov0_{c} + 1; end")
        cov_rep.append(f"    $display(\"COVER {c} 1:%0d 0:%0d\", cov1_{c}, cov0_{c});")
    cov_init = " ".join(f"cov1_{c} = 0; cov0_{c} = 0;" for c in cover)
    gen = "".join(f"  initial {c} = 0;\n  always #{h} {c} = ~{c};\n" for c, h in clocks.items())
    conns_g = ", ".join(f".{n}({n}{'_g' if d == 'output' else ''})" for n, d, w in pl)
    conns_t = ", ".join(f".{n}({n}{'_t' if d == 'output' else ''})" for n, d, w in pl)
    chk = "\n".join(checks)
    return f"""`timescale 1ns/1ps
module tb;
{chr(10).join(decl)}
  integer cyc, errors, k;
{chr(10).join(cov_decl)}
  {gold} {_param_str(params)} u_gold ({conns_g});
  {gate} {_param_str(params)} u_gate ({conns_t});
{gen}  initial begin
    errors = 0; {cov_init}
    #0.25;
    for (cyc = 0; cyc < {vectors}; cyc = cyc + 1) begin
{chr(10).join(early_d)}
      #0.25;
      if (cyc >= {settle}) begin
{chk}
      end
{chr(10).join(cov_upd)}
      #0.25;
{chr(10).join(late_d)}
      #0.15;
      if (cyc >= {settle}) begin
{chk}
      end
      #0.35;
    end
{chr(10).join(cov_rep)}
    if (errors == 0) $display("SIM PASS %0d vectors", {vectors});
    else $display("SIM FAIL %0d mismatches", errors);
    $finish;
  end
endmodule
"""


def spec(ip: str, params: dict, out: Path) -> dict:
    m = entry(ip)
    files = [*rtl_files(ip), *spec_files(ip)]
    pl = tb.ports(ip, rtl_files(ip), params)
    base = dict(clocks=dict(m.get("clocks") or {m["clock"]: 5}), bias=m.get("bias") or {},
                sticky=m.get("x_sticky") or {},
                tie_high=m.get("tie_high", ()), tie_low=m.get("tie_low", ()),
                vectors=m.get("vectors", 20000))
    variants = m.get("x_variants") or [{}]
    cover = []
    for c in m.get("x_cover", ()):
        if isinstance(c, dict):     # {output: condition on the parameters}
            cover += [n for n, cond in c.items() if eval(cond, {}, dict(params))]
        else:
            cover.append(c)
    totals = {c: [0, 0] for c in cover}
    cover_log, details = [], []
    for i, v in enumerate(variants):
        kw = {**base, **v}
        text = phased_tb(pl, f"{ip}_ref", ip, params, kw["clocks"], resets(m),
                         tie_high=kw["tie_high"], tie_low=kw["tie_low"], bias=kw["bias"],
                         sticky=kw["sticky"],
                         dont_care=m.get("dont_care"), late=m.get("x_late", ()),
                         cover=cover, vectors=kw["vectors"],
                         settle=m.get("x_settle", 40), reset_p=m.get("x_reset_p", 1.0 / 400),
                         reset_len=m.get("x_reset_len", 1))
        ok, txt = tb.run(text, files, out, f"spec_tb{i}", timeout=sim_timeout(ip, 3600))
        log = (out / f"spec_tb{i}.log")
        lines = log.read_text().splitlines() if log.exists() else []
        cov = [ln for ln in lines if ln.startswith("COVER ")]
        for ln in cov:
            name, one, zero = ln.split()[1:4]
            totals[name][0] += int(one.split(":")[1])
            totals[name][1] += int(zero.split(":")[1])
        cover_log.append(f"v{i} {kw['clocks']}: " + "; ".join(c[6:] for c in cov))
        if not ok:
            details.append(f"variant {i} ({v}): {txt[-1200:]}")
    holes = [c for c, (one, zero) in totals.items() if one == 0 or zero == 0]
    if holes:
        details.append(f"coverage holes (never seen both 0 and 1): {holes}")
    res = {"spec": "FAIL" if details else "SIM_PASS", "cover": cover_log}
    if details:
        res["detail"] = "\n".join(details)
    return res
