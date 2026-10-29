"""Spec check for the fixed-point math family DW_exp2, DW_log2, DW_ln,
DW_inv_sqrt, DW_sincos (manifest `spec_hook: fxp:check`;
doc/families/fxp.md).

The RTL is simulated (Icarus) and every output is checked against the
exact reference tests/fxp/fxpref.py:

  - exp2, log2, ln: the faithful-rounding contract, z in {floor(E),
    floor(E)+1} with floor(E) certified by bounded-error decimal arithmetic
    (exactly E where E is an integer: a = 0, resp. a = 1.0);
  - inv_sqrt: b and t compared bit for bit with exact integer results;
  - sincos: the faithful contract on the two's complement WAVE (exactly E
    at multiples of pi/2); the input vector is {SIN_COS, A}.

  - EXHAUSTIVE (every input) when 2^width <= EXHAUSTIVE_MAX: reported as
    PROVEN, and the detail says so.
  - otherwise directed vectors (0, 1, all ones, every power of two and its
    neighbours, the normalization boundaries, bit patterns) plus random ones,
    at least RANDOM_MIN in total: reported as SIM_PASS.

    check(ip, params, out_dir) -> {"spec": "PROVEN"|"SIM_PASS"|"FAIL", "detail": ...}
"""
from __future__ import annotations

import os
import random
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIBROOT = HERE.parent.parent
sys.path.insert(0, str(LIBROOT / "tests" / "fxp"))
sys.path.insert(0, str(HERE.parent))

import fxpref as R  # noqa: E402
from manifest import rtl_files  # noqa: E402

# Icarus Verilog: IVERILOG_BIN (its bin directory), else iverilog on PATH
IVERILOG = Path(os.environ.get("IVERILOG_BIN") or Path(shutil.which("iverilog") or "iverilog").parent)
EXHAUSTIVE_MAX = 1 << 21
RANDOM_MIN = int(os.environ.get("CIP_FXP_VECTORS", 60_000))


def _ops(ip: str, p: dict):
    """-> (width, outputs [(name, width)], check(a, got) -> (ok, wanted)
    [, input connections, default ".a(v)"])."""
    if ip == "DW_sincos":
        n, m = int(p.get("A_width", 24)), int(p.get("WAVE_width", 25))

        def chk(v, g):
            return R.sincos_check(n, m, v & ((1 << n) - 1), v >> n, g["WAVE"])
        return n + 1, [("WAVE", m)], chk, f".A(v[{n - 1}:0]), .SIN_COS(v[{n}])"
    if ip == "DW_inv_sqrt":
        n = int(p.get("a_width", 8))

        def chk(a, g):
            b, t = R.inv_sqrt(n, a)
            return (g["b"], g["t"]) == (b, t), f"b={b:#x} t={t}"
        return n, [("b", n), ("t", 1)], chk
    n = int(p.get("op_width", 8))
    if ip == "DW_exp2":
        return n, [("z", n)], lambda a, g: R.exp2_check(n, a, g["z"])
    base2 = ip == "DW_log2"
    return n, [("z", n)], lambda a, g: R.log_check(n, a, g["z"], base2)


def directed(n: int) -> list[int]:
    m = (1 << n) - 1
    v = {0, 1, 2, 3, m, m - 1, m - 2}
    for k in range(n):
        for d in (-2, -1, 0, 1, 2):
            v.add(((1 << k) + d) & m)
            v.add(((1 << (n - 1)) | (1 << k)) + d & m)      # 1.0 + 2^-j neighbours
            v.add(((1 << (n - 2)) | (1 << k) if n > 1 else 0) + d & m)
        v.add(m >> k)
        v.add((m << k) & m)
    for pat in (0x5, 0xA, 0x3, 0xC, 0x6, 0x9):
        x = 0
        for _ in range(n // 4 + 1):
            x = (x << 4) | pat
        v.add(x & m)
        v.add((x & m) | (1 << (n - 1)))
    return sorted(v)


def gen_vectors(n: int, rng: random.Random):
    if (1 << n) <= EXHAUSTIVE_MAX:
        return list(range(1 << n)), True
    vecs = directed(n)
    m = (1 << n) - 1
    while len(vecs) < RANDOM_MIN:
        c = rng.randrange(8)
        if c == 0:      # near 1.0 for the logs / near 0 for exp2
            x = (1 << (n - 1)) | rng.getrandbits(rng.randrange(1, n))
        elif c == 1:    # near the top
            x = m - rng.getrandbits(rng.randrange(1, n))
        elif c == 2:    # small values
            x = rng.getrandbits(rng.randrange(1, n))
        else:
            x = rng.getrandbits(n)
        vecs.append(x & m)
    return vecs, False


def _tb(ip, params, n, outs, inconn=".a(v)"):
    ow = sum(w for _, w in outs)
    pstr = ", ".join(f".{k}({v})" for k, v in params.items())
    decl = "\n".join(f"  wire [{w - 1}:0] o_{nm};" for nm, w in outs)
    conn = ", ".join(f".{nm}(o_{nm})" for nm, _ in outs)
    cat = ", ".join(f"o_{nm}" for nm, _ in outs)
    return f"""`timescale 1ns/1ps
module tb;
  reg [{n - 1}:0] v;
{decl}
  wire [{ow - 1}:0] o = {{{cat}}};
  {ip} #({pstr}) dut ({inconn}, {conn});
  integer fi, fo, r;
  initial begin
    fi = $fopen("vec_in.hex", "r");
    fo = $fopen("vec_out.hex", "w");
    r = $fscanf(fi, "%h\\n", v);
    while (r == 1) begin
      #1;
      $fwrite(fo, "%h\\n", o);
      r = $fscanf(fi, "%h\\n", v);
    end
    $fclose(fo);
    $finish;
  end
endmodule
"""


def check(ip: str, params: dict, out_dir) -> dict:
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    bad_ref = R.selfcheck(random.Random(sum(ip.encode())), 200)
    if bad_ref:
        return {"spec": "FAIL", "detail": f"reference model failed {bad_ref} self-checks"}
    n, outs, chk, *inconn = _ops(ip, params)
    rng = random.Random(f"{ip}{sorted(params.items())}")
    vecs, exhaustive = gen_vectors(n, rng)
    hexw = (n + 3) // 4
    with open(out / "vec_in.hex", "w") as fh:
        fh.writelines(f"{v:0{hexw}x}\n" for v in vecs)
    (out / "fxp_tb.sv").write_text(_tb(ip, params, n, outs, *inconn))
    files = [str(p) for p in rtl_files(ip)]
    c = subprocess.run([str(IVERILOG / "iverilog"), "-g2012", "-DSYNTHESIS", "-s", "tb", "-o",
                        str(out / "fxp_tb.vvp"), str(out / "fxp_tb.sv"), *files],
                       capture_output=True, text=True)
    if c.returncode != 0:
        return {"spec": "FAIL", "detail": "COMPILE ERROR: " + (c.stdout + c.stderr)[-1500:]}
    r = subprocess.run([str(IVERILOG / "vvp"), "-n", str(out / "fxp_tb.vvp")], cwd=out,
                       capture_output=True, text=True, timeout=7200)
    lines = (out / "vec_out.hex").read_text().split()
    if len(lines) != len(vecs):
        return {"spec": "FAIL", "detail": f"simulation produced {len(lines)} of {len(vecs)} results: "
                + (r.stdout + r.stderr)[-800:]}
    bad, msgs = 0, []
    for a, line in zip(vecs, lines):
        if "x" in line or "z" in line:
            good, want = False, "no X/Z"
        else:
            x, g, pos = int(line, 16), {}, sum(w for _, w in outs)
            for nm, w in outs:
                pos -= w
                g[nm] = (x >> pos) & ((1 << w) - 1)
            good, want = chk(a, g)
        if not good:
            bad += 1
            if len(msgs) < 8:
                msgs.append(f"a={a:#x}: rtl {line} ref {want}")
    nv = len(vecs)
    how = (f"exhaustive: all {nv} inputs" if exhaustive else f"{nv} directed+random vectors")
    how += (", b and t compared exactly with integer arithmetic" if ip == "DW_inv_sqrt"
            else ", checked against the faithful contract |out - exact| < 1 ulp (certified floor)")
    (out / "fxp_check.log").write_text(f"{how}\nmismatches: {bad}\n" + "\n".join(msgs) + "\n")
    if bad:
        return {"spec": "FAIL", "detail": f"{bad} of {nv} vectors fail ({how}):\n" + "\n".join(msgs)}
    return {"spec": "PROVEN" if exhaustive else "SIM_PASS", "detail": how,
            "vectors": nv, "exhaustive": exhaustive}
