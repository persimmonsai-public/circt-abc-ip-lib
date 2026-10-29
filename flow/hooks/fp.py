"""Spec check for the DW_fp_* family (manifest `spec_hook: fp:check`).

SAT on fp32 datapaths does not finish, so the RTL is instead simulated
(Icarus) against the exact reference model tests/fp/fpref.py, comparing
every output bit (z and status) on every vector:

  - EXHAUSTIVE when every input combination (all operand bit patterns x all
    8 rnd codes x every control input) fits in EXHAUSTIVE_MAX vectors. Only
    this is reported as PROVEN, and the detail says so.
  - otherwise directed vectors (+-0, +-inf, qNaN/sNaN, min/max normal and
    subnormal, 1 and its neighbours, rounding/overflow/underflow/cancel-
    lation boundaries, every rnd code) plus biased random ones; at least
    RANDOM_MIN in total. Reported as SIM_PASS.

    check(ip, params, out_dir) -> {"spec": "PROVEN"|"SIM_PASS"|"FAIL", "detail": ...}
"""
from __future__ import annotations

import itertools
import os
import random
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIBROOT = HERE.parent.parent
sys.path.insert(0, str(LIBROOT / "tests" / "fp"))
sys.path.insert(0, str(HERE.parent))

import crosscheck  # noqa: E402
import fpref as R  # noqa: E402
from manifest import rtl_files  # noqa: E402

# Icarus Verilog: IVERILOG_BIN (its bin directory), else iverilog on PATH
IVERILOG = Path(os.environ.get("IVERILOG_BIN") or Path(shutil.which("iverilog") or "iverilog").parent)
EXHAUSTIVE_MAX = 2_200_000
# directed cross products larger than this are sampled (dp3, dp4)
DIRECTED_MAX = 20_000_000
# CIP_FP_VECTORS raises the non-exhaustive vector count for one-off deep runs
RANDOM_MIN = int(os.environ.get("CIP_FP_VECTORS", 60_000))


def _ops(f: R.Fmt, p: dict):
    """ip -> (inputs [(name, width, kind)], outputs [(name, width)], ref(values) -> tuple)."""
    W = f.w
    fp = lambda n: (n, W, "fp")  # noqa: E731
    rnd = ("rnd", 3, "rnd")
    zs = [("z", W), ("status", 8)]
    isize = int(p.get("isize", 32))
    isign = int(p.get("isign", 1))
    return {
        "DW_fp_add": ([fp("a"), fp("b"), rnd], zs, lambda v: R.add(f, v["a"], v["b"], v["rnd"])),
        "DW_fp_sub": ([fp("a"), fp("b"), rnd], zs, lambda v: R.add(f, v["a"], v["b"], v["rnd"], 1)),
        "DW_fp_addsub": ([fp("a"), fp("b"), rnd, ("op", 1, "bit")], zs,
                         lambda v: R.add(f, v["a"], v["b"], v["rnd"], v["op"])),
        "DW_fp_mult": ([fp("a"), fp("b"), rnd], zs, lambda v: R.mult(f, v["a"], v["b"], v["rnd"])),
        "DW_fp_div": ([fp("a"), fp("b"), rnd], zs, lambda v: R.div(f, v["a"], v["b"], v["rnd"])),
        "DW_fp_recip": ([fp("a"), rnd], zs, lambda v: R.recip(f, v["a"], v["rnd"])),
        "DW_fp_sqrt": ([fp("a"), rnd], zs, lambda v: R.sqrt(f, v["a"], v["rnd"])),
        "DW_fp_mac": ([fp("a"), fp("b"), fp("c"), rnd], zs,
                      lambda v: R.mac(f, v["a"], v["b"], v["c"], v["rnd"])),
        "DW_fp_dp2": ([fp("a"), fp("b"), fp("c"), fp("d"), rnd], zs,
                      lambda v: R.dp2(f, v["a"], v["b"], v["c"], v["d"], v["rnd"])),
        "DW_fp_sum3": ([fp("a"), fp("b"), fp("c"), rnd], zs,
                       lambda v: R.sum3(f, v["a"], v["b"], v["c"], v["rnd"])),
        "DW_fp_sum4": ([fp("a"), fp("b"), fp("c"), fp("d"), rnd], zs,
                       lambda v: R.sum4(f, v["a"], v["b"], v["c"], v["d"], v["rnd"])),
        "DW_fp_dp3": ([fp(n) for n in "abcdef"] + [rnd], zs,
                      lambda v: R.dp3(f, *[v[n] for n in "abcdef"], v["rnd"])),
        "DW_fp_dp4": ([fp(n) for n in "abcdefgh"] + [rnd], zs,
                      lambda v: R.dp4(f, *[v[n] for n in "abcdefgh"], v["rnd"])),
        "DW_fp_square": ([fp("a"), rnd], zs, lambda v: R.square(f, v["a"], v["rnd"])),
        "DW_fp_invsqrt": ([fp("a"), rnd], zs, lambda v: R.invsqrt(f, v["a"], v["rnd"])),
        "DW_fp_exp2": ([("a", W, "fpx")], zs, None, lambda v, g: R.exp_check(f, v["a"], g["z"], g["status"])),
        "DW_fp_exp": ([("a", W, "fpx")], zs, None,
                      lambda v, g: R.exp_check(f, v["a"], g["z"], g["status"], base2=False)),
        "DW_fp_log2": ([("a", W, "fpl")], zs, None, lambda v, g: R.log_check(f, v["a"], g["z"], g["status"])),
        "DW_fp_ln": ([("a", W, "fpl")], zs, None,
                     lambda v, g: R.log_check(f, v["a"], g["z"], g["status"], base2=False)),
        "DW_fp_sincos": ([("a", W, "fps"), ("sin_cos", 1, "bit")], zs, None,
                         lambda v, g: (R.sincos_pi_check if int(p.get("pi_multiple", 1)) else R.sincos_rad_check)(
                             f, v["a"], v["sin_cos"], g["z"], g["status"])),
        "DW_fp_cmp": ([fp("a"), fp("b"), ("zctr", 1, "bit")],
                      [("aeqb", 1), ("altb", 1), ("agtb", 1), ("unordered", 1),
                       ("z0", W), ("z1", W), ("status0", 8), ("status1", 8)],
                      lambda v: R.cmp(f, v["a"], v["b"], v["zctr"])),
        "DW_fp_flt2i": ([fp("a"), rnd], [("z", isize), ("status", 8)],
                        lambda v: R.flt2i(f, isize, v["a"], v["rnd"])),
        "DW_fp_i2flt": ([("a", isize, "int"), rnd], zs,
                        lambda v: R.i2flt(f, isize, isign, v["a"], v["rnd"])),
    }


# ---------------------------------------------------------------- vectors
def directed_fp(f: R.Fmt) -> list[int]:
    fm = (1 << f.sig) - 1
    one = f.bias
    vals = [
        f.pack(0, 0, 0), f.pack(0, f.efull, 0), f.qnan, f.pack(0, f.efull, 1),   # 0 inf qNaN sNaN
        f.pack(0, f.efull, fm),                                                  # qNaN, all ones
        f.pack(0, 0, 1), f.pack(0, 0, fm), f.pack(0, 0, 1 << (f.sig - 1)),       # subnormals
        f.pack(0, 1, 0), f.pack(0, 1, 1), f.pack(0, f.efull - 1, fm),            # min/max normal
        f.pack(0, f.efull - 1, 0), f.pack(0, one, 0), f.pack(0, one, 1),         # 1, 1+ulp
        f.pack(0, one - 1, fm), f.pack(0, one + 1, 0), f.pack(0, one, fm),       # 1-ulp/2, 2
    ]
    vals = [v for v in vals if v < (1 << (f.w - 1))]
    out = []
    for v in dict.fromkeys(vals):
        out += [v, v | (1 << (f.w - 1))]
    return out


def rand_fp(f: R.Fmt, rng: random.Random, near=None) -> int:
    s = rng.randrange(2)
    fm = (1 << f.sig) - 1
    if near is not None and rng.randrange(2):
        # partner for cancellation / alignment / rounding boundaries
        ne = (near >> f.sig) & f.efull
        nf = near & fm
        d = rng.choice([0, 0, 1, 2, 3, f.sig, f.sig + 1, f.sig + 2, f.sig + 3, f.sig + 4,
                        rng.randrange(f.sig + 6)])
        e = min(max(ne - d * rng.choice([1, -1]), 0), f.efull - 1)
        fr = (nf + rng.choice([0, 1, -1, 2, -2, 1 << (f.sig - 1)])) & fm
        if rng.randrange(3) == 0:
            fr = rng.randrange(fm + 1)
        return f.pack(rng.choice([s, (near >> (f.w - 1)) ^ 1]), e, fr)
    c = rng.randrange(16)
    if c == 0:
        return f.pack(s, 0, rng.randrange(fm + 1))
    if c == 1:
        return f.pack(s, f.efull, rng.choice([0, 1, fm, 1 << (f.sig - 1), rng.randrange(fm + 1)]))
    if c in (2, 3):
        return f.pack(s, rng.choice([1, 2, f.efull - 1, f.efull - 2, f.bias, f.bias + 1,
                                     f.bias - 1, rng.randrange(1, f.efull)]),
                      rng.choice([0, fm, 1, fm - 1, 1 << (f.sig - 1), rng.randrange(fm + 1)]))
    if c == 4:   # around the exponent range edges, for products/quotients
        return f.pack(s, rng.choice([rng.randrange(1, f.bias // 2 + 2),
                                     rng.randrange(f.efull - f.bias // 2 - 2, f.efull)]),
                      rng.randrange(fm + 1))
    return rng.randrange(1 << f.w)


def directed_int(isize: int) -> list[int]:
    m = (1 << isize) - 1
    v = {0, 1, 2, 3, m, m - 1, 1 << (isize - 1), (1 << (isize - 1)) - 1, (1 << (isize - 1)) + 1}
    for k in range(isize):
        for d in (-1, 0, 1):
            v.add(((1 << k) + d) & m)
            v.add((-(1 << k) + d) & m)
    return sorted(v)


_HARD = {}


def hard_radians(f: R.Fmt) -> list[int]:
    """Positive inputs m * 2^E closest to a multiple of pi/2, one per
    exponent: m is the continued-fraction denominator q < 2^P minimizing
    ||q * 2^(E+1)/pi|| (best approximations), so these are the hardest
    arguments for the radian reduction."""
    key = (f.sig, f.exp)
    if key not in _HARD:
        import math
        from fractions import Fraction
        inv = Fraction(1 / R._pi600())
        P, out = f.sig + 1, []
        for e in range(1, f.efull):
            E = e - f.bias - f.sig
            alpha = (Fraction(2) ** (E + 1) * inv) % 1
            best, x, p0, q0, p1, q1 = None, alpha, 0, 1, 1, 0
            while x:
                ai = math.floor(x)
                p0, q0, p1, q1 = p1, q1, ai * p1 + p0, ai * q1 + q0
                if q1 >= 1 << P:
                    break
                d = (q1 * alpha) % 1
                d = min(d, 1 - d)
                if best is None or d < best[0]:
                    best = (d, q1)
                fr = x - ai
                x = 1 / fr if fr else 0
            if best:
                q = best[1]
                sh = P - q.bit_length()            # normalize: q * 2^E = (q << sh) * 2^(E - sh)
                ee = e - sh
                if ee >= 1:
                    out.append(f.pack(0, ee, (q << sh) & ((1 << f.sig) - 1)))
        _HARD[key] = out or [f.pack(0, f.bias, 0)]
    return _HARD[key]


def gen_vectors(ins, f: R.Fmt, rng: random.Random, p: dict | None = None):
    """(list of {name: value}, exhaustive?)"""
    p = p or {}
    space = 1
    for _, w, _ in ins:
        space *= 1 << w
    if space <= EXHAUSTIVE_MAX:
        names = [n for n, _, _ in ins]
        rngs = [range(1 << w) for _, w, _ in ins]
        return [dict(zip(names, t)) for t in itertools.product(*rngs)], True
    vecs = []
    dfp = directed_fp(f)
    pools = []
    for n, w, k in ins:
        pools.append(dfp if k in ("fp", "fpx", "fpl", "fps") else directed_int(w) if k == "int" else list(range(1 << w)))
    ncomb = 1
    for pl in pools:
        ncomb *= len(pl)
    if ncomb <= DIRECTED_MAX:
        combos = list(itertools.product(*pools))
        rng.shuffle(combos)
        combos = combos[:RANDOM_MIN // 2]
    else:   # too many operands for the full cross product: sample it
        combos = [tuple(rng.choice(pl) for pl in pools) for _ in range(RANDOM_MIN // 2)]
    for t in combos:
        vecs.append({n: x for (n, _, _), x in zip(ins, t)})
    while len(vecs) < RANDOM_MIN:
        v, first = {}, None
        for n, w, k in ins:
            if k == "fpx" and rng.randrange(2):
                # exponential input: the interesting range |a| < 2^(exp_width+1)
                x = f.pack(rng.randrange(2), rng.randrange(max(1, f.bias - f.sig - 4),
                                                           min(f.efull, f.bias + f.exp + 1)),
                           rng.randrange(1 << f.sig))
            elif k == "fpl" and rng.randrange(2):
                # logarithm input: within a few ulps of 1 (tiny results) or of
                # a power of two (exact / near-exact results)
                e = f.bias + (rng.choice((0, -1)) if rng.randrange(2) else rng.randrange(1 - f.bias, f.bias))
                d = rng.getrandbits(rng.randrange(1, f.sig + 1))
                x = f.pack(0, max(e, 1), d if e >= f.bias else ((1 << f.sig) - 1 - d) & ((1 << f.sig) - 1))
            elif k == "fps" and rng.randrange(2):
                # sin/cos input: a few ulps from k/2 (pi_multiple = 1: results
                # near 0 or +-1), a known hard radian argument, or tiny
                c = rng.randrange(6)
                if c == 0 and not int(p.get("pi_multiple", 1)):
                    x = rng.choice(hard_radians(f)) ^ rng.getrandbits(2)
                elif c < 4:
                    e = f.bias + rng.randrange(-1, min(f.sig + 2, f.bias))
                    fr = rng.getrandbits(rng.randrange(1, f.sig + 1))
                    fr = fr if rng.randrange(2) else ((1 << f.sig) - 1 - fr)
                    x = f.pack(rng.randrange(2), max(e, 1), fr & ((1 << f.sig) - 1))
                else:
                    x = f.pack(rng.randrange(2), rng.randrange(0, max(1, f.bias - f.sig // 2)),
                               rng.getrandbits(f.sig))
            elif k in ("fp", "fpx", "fpl", "fps"):
                x = rand_fp(f, rng, first)
                first = x if first is None else first
            elif k == "int":
                x = rng.choice(directed_int(w)) if rng.randrange(4) == 0 else rng.getrandbits(w)
            else:
                x = rng.randrange(1 << w)
            v[n] = x
        vecs.append(v)
    return vecs, False


def _scale(f: R.Fmt, x: int, k: int) -> int:
    """x with its exponent field moved by k (clamped to the finite range;
    subnormals and specials are returned unchanged)."""
    e = (x >> f.sig) & f.efull
    if e in (0, f.efull):
        return x
    e = min(max(e + k, 1), f.efull - 1)
    return (x & ~(f.efull << f.sig)) | (e << f.sig)


def _neg(f: R.Fmt, x: int) -> int:
    return x ^ (1 << (f.w - 1))


def _ulp(f: R.Fmt, x: int, d: int) -> int:
    """x moved by d units in the last place of its encoding (finite only)."""
    m = (1 << (f.w - 1)) - 1
    mag = min(max((x & m) + d, 0), f.pack(0, f.efull - 1, (1 << f.sig) - 1))
    return (x & ~m) | mag


def cancel_vectors(ip: str, f: R.Fmt, rng: random.Random, n: int) -> list[dict]:
    """Multi-term sums and dot products whose large terms cancel exactly or
    nearly (x - x, 2x - x - x, x*y - x*y, (2x)*y - x*y - x*y, +-1 ulp), next
    to small terms at any distance below them (also below the format's
    grid), plus inf - inf and 0 * inf next to finite terms, and terms of one
    sign all near the largest exponent (the accumulator's top carry bits)."""
    out = []
    terms = {"DW_fp_sum4": 4, "DW_fp_dp3": 3, "DW_fp_dp4": 4}[ip]
    prod = ip != "DW_fp_sum4"
    names = "abcdefgh"

    def top(s):     # sign s, mostly the largest finite exponent, upper fractions
        e = f.efull - 1 - (rng.randrange(4) == 0)
        return f.pack(s, e, (1 << f.sig) - 1 - rng.randrange(1 << max(f.sig - 1, 0)))

    for _ in range(n):
        big = [rand_fp(f, rng) for _ in range(2)]
        if prod:
            ts = [(rand_fp(f, rng), rand_fp(f, rng)) for _ in range(terms)]
            x, y = big
            c = rng.randrange(6)
            if c == 0:      # p1 = -p0 exactly
                ts[0], ts[1] = (x, y), (x, _neg(f, y))
            elif c == 1:    # p1 = -p0 by swapped factors
                ts[0], ts[1] = (x, y), (_neg(f, y), x)
            elif c == 2:    # near cancellation
                ts[0], ts[1] = (x, y), (_ulp(f, x, rng.choice([-2, -1, 1, 2])), _neg(f, y))
            elif c == 3 and terms >= 3:   # (2x)y - xy - xy = 0
                ts[0], ts[1], ts[2] = (_scale(f, x, 1), y), (_neg(f, x), y), (x, _neg(f, y))
            elif c == 4:    # special products
                sp = rng.choice([f.inf(rng.randrange(2)), f.zero(rng.randrange(2)), f.qnan])
                ts[rng.randrange(terms)] = (sp, rng.choice([f.inf(1), f.zero(0), x]))
            elif c == 5:    # every product large and of one sign
                s = rng.randrange(2)
                ts = [(top(sa), top(sa ^ s)) for sa in (rng.randrange(2) for _ in range(terms))]
            # remaining terms: small, at a random distance below
            for i in range(2 if c != 3 else 3, terms if c != 5 else 0):
                if rng.randrange(2):
                    ts[i] = (_scale(f, x, -rng.randrange(1, 4 * f.sig + 8)),
                             _scale(f, y, -rng.randrange(0, 2 * f.sig + 4)))
            vals = [v for t in ts for v in t]
        else:
            vals = [rand_fp(f, rng) for _ in range(terms)]
            x = big[0]
            c = rng.randrange(6)
            if c == 0:
                vals[0], vals[1] = x, _neg(f, x)
            elif c == 1:
                vals[0], vals[1] = x, _neg(f, _ulp(f, x, rng.choice([-2, -1, 1, 2])))
            elif c == 2:    # 2x - x - x = 0
                vals[0], vals[1], vals[2] = _scale(f, x, 1), _neg(f, x), _neg(f, x)
            elif c == 3:    # two cancelling pairs
                y = _scale(f, x, -rng.randrange(1, 2 * f.sig + 4))
                vals = [x, _neg(f, x), y, _neg(f, _ulp(f, y, rng.choice([0, 0, 1, -1])))]
            elif c == 4:
                vals[rng.randrange(4)] = f.inf(0)
                vals[rng.randrange(4)] = rng.choice([f.inf(1), f.inf(0), f.qnan])
            elif c == 5:    # every term large and of one sign
                s = rng.randrange(2)
                vals = [top(s) for _ in range(terms)]
            for i in range(2 if c < 2 else 3 if c == 2 else 4, terms if c != 5 else 0):
                if rng.randrange(2):
                    vals[i] = _scale(f, x, -rng.randrange(1, 2 * f.sig + 8))
            order = list(range(terms))
            rng.shuffle(order)
            vals = [vals[i] for i in order]
        if prod:            # shuffle the products, and the factors within each
            pr = [(vals[2 * i], vals[2 * i + 1]) if rng.randrange(2) else (vals[2 * i + 1], vals[2 * i])
                  for i in range(terms)]
            rng.shuffle(pr)
            vals = [v for t in pr for v in t]
        v = {names[i]: vals[i] for i in range(len(vals))}
        v["rnd"] = rng.randrange(8)
        out.append(v)
    return out


# ---------------------------------------------------------------- testbench
def _tb(ip, params, ins, outs):
    iw = sum(w for _, w, _ in ins)
    ow = sum(w for _, w in outs)
    pstr = ", ".join(f".{k}({v})" for k, v in params.items())
    decl, conn, pos = [], [], iw
    for n, w, _ in ins:
        conn.append(f".{n}(v[{pos - 1}:{pos - w}])")
        pos -= w
    for n, w in outs:
        decl.append(f"  wire [{w - 1}:0] o_{n};")
        conn.append(f".{n}(o_{n})")
    cat = ", ".join(f"o_{n}" for n, _ in outs)
    return f"""`timescale 1ns/1ps
module tb;
  reg [{iw - 1}:0] v;
{chr(10).join(decl)}
  wire [{ow - 1}:0] o = {{{cat}}};
  {ip} #({pstr}) dut ({", ".join(conn)});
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


def _pack(vals, fields):
    x = 0
    for (n, w), val in zip(fields, vals):
        x = (x << w) | (val & ((1 << w) - 1))
    return x


def _unpack(x, fields):
    out, pos = {}, sum(w for _, w in fields)
    for n, w in fields:
        pos -= w
        out[n] = (x >> pos) & ((1 << w) - 1)
    return out


def check(ip: str, params: dict, out_dir) -> dict:
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    # the reference itself, against native IEEE float16/32/64 (RNE only)
    xn, xbad = crosscheck.run(300, seed=sum(ip.encode()), quiet=True)
    if xbad:
        return {"spec": "FAIL", "detail": f"reference model disagrees with numpy on {xbad} of {xn}"}
    f = R.Fmt(int(params["sig_width"]), int(params["exp_width"]))
    ins, outs, ref, *chk = _ops(f, params)[ip]
    chk = chk[0] if chk else None
    rng = random.Random(f"{ip}{sorted(params.items())}")
    vecs, exhaustive = gen_vectors(ins, f, rng, params)
    if not exhaustive and ip in ("DW_fp_sum4", "DW_fp_dp3", "DW_fp_dp4"):
        # a third of the random half: structured cancellation
        k = len(vecs) // 6
        vecs[-k:] = cancel_vectors(ip, f, rng, k)
    infields = [(n, w) for n, w, _ in ins]
    hexw = (sum(w for _, w in infields) + 3) // 4
    with open(out / "vec_in.hex", "w") as fh:
        for v in vecs:
            fh.write(f"{_pack([v[n] for n, _ in infields], infields):0{hexw}x}\n")
    (out / "fp_tb.sv").write_text(_tb(ip, params, ins, outs))
    files = [str(p) for p in rtl_files(ip)]
    c = subprocess.run([str(IVERILOG / "iverilog"), "-g2012", "-DSYNTHESIS", "-s", "tb", "-o",
                        str(out / "fp_tb.vvp"), str(out / "fp_tb.sv"), *files],
                       capture_output=True, text=True)
    if c.returncode != 0:
        return {"spec": "FAIL", "detail": "COMPILE ERROR: " + (c.stdout + c.stderr)[-1500:]}
    r = subprocess.run([str(IVERILOG / "vvp"), "-n", str(out / "fp_tb.vvp")], cwd=out,
                       capture_output=True, text=True, timeout=7200)
    lines = (out / "vec_out.hex").read_text().split()
    if len(lines) != len(vecs):
        return {"spec": "FAIL", "detail": f"simulation produced {len(lines)} of {len(vecs)} results: "
                + (r.stdout + r.stderr)[-800:]}
    bad, msgs = 0, []
    for v, line in zip(vecs, lines):
        if "x" in line or "z" in line:
            got = None
        else:
            got = _unpack(int(line, 16), outs)
        if chk is not None:     # accuracy contract instead of one exact answer
            good, want = (False, "no X/Z") if got is None else chk(v, got)
        else:
            want = dict(zip([n for n, _ in outs], ref(v)))
            good = got == want
            want = { k: hex(x) for k, x in want.items()}
        if not good:
            bad += 1
            if len(msgs) < 8:
                msgs.append(f"in {{{', '.join(f'{k}={x:#x}' for k, x in v.items())}}}: "
                            f"rtl {line if got is None else {k: hex(x) for k, x in got.items()}} "
                            f"ref {want}")
    n = len(vecs)
    how = (f"exhaustive: all {n} input combinations (every operand bit pattern x every rnd/control code)"
           if exhaustive else f"{n} directed+random vectors")
    if chk is not None:
        how += ", checked against the faithful-rounding contract"
    (out / "fp_check.log").write_text(f"{how}\nmismatches: {bad}\n" + "\n".join(msgs) + "\n")
    if bad:
        return {"spec": "FAIL", "detail": f"{bad} of {n} vectors mismatch ({how}):\n" + "\n".join(msgs)}
    return {"spec": "PROVEN" if exhaustive else "SIM_PASS",
            "detail": f"{how}; reference cross-checked against numpy on {xn} RNE cases",
            "vectors": n, "exhaustive": exhaustive}


# ---------------------------------------------------------------- DW_fp_div_seq
def _seq_tb(ip, params, W):
    pstr = ", ".join(f".{k}({v})" for k, v in params.items())
    iw = 2 + 3 + 2 * W
    return f"""`timescale 1ns/1ps
module tb;
  reg clk;
  reg [{iw - 1}:0] v, nv;
  wire rst_n = v[{iw - 1}];
  wire start = v[{iw - 2}];
  wire [2:0] rnd = v[{iw - 3}:{2 * W}];
  wire [{W - 1}:0] a = v[{2 * W - 1}:{W}];
  wire [{W - 1}:0] b = v[{W - 1}:0];
  wire [{W - 1}:0] z;
  wire [7:0] status;
  wire complete;
  {ip} #({pstr}) dut (.a(a), .b(b), .rnd(rnd), .clk(clk), .rst_n(rst_n), .start(start),
    .z(z), .status(status), .complete(complete));
  initial clk = 1'b0;
  always #5 clk = ~clk;
  integer fi, fo, r;
  initial begin
    v = 0;
    fi = $fopen("vec_in.hex", "r");
    fo = $fopen("vec_out.hex", "w");
    r = $fscanf(fi, "%h\\n", nv);
    while (r == 1) begin
      @(negedge clk);
      v = nv;                   // inputs change at the falling edge
      #4;                       // sampled 1 ns before the rising edge
      $fwrite(fo, "%h\\n", {{complete, z, status}});
      r = $fscanf(fi, "%h\\n", nv);
    end
    $fclose(fo);
    $finish;
  end
endmodule
"""


def div_seq_stimulus(f: R.Fmt, p: dict, ops: list, rng: random.Random):
    """Cycle-by-cycle inputs [(rst_n, start, rnd, a, b)] that run every op in
    `ops` to completion, interleaved with protocol stress: operand / rnd
    changes while busy (input_mode = 1), idle gaps, aborts (start while
    busy, including at the completing edge) and reset pulses mid-operation.
    The extra (aborted) operations are random."""
    L = int(p["num_cyc"]) - 1 - int(p.get("early_start", 0))
    im = int(p.get("input_mode", 1))
    cyc = [(0, 0, 0, 0, 0), (0, 0, 0, 0, 0)]
    rbits = lambda: rng.getrandbits(f.w)  # noqa: E731
    for (rnd, a, b) in ops:
        k = rng.randrange(40)
        if k == 0 or k == 1:          # an aborted operation first
            xa, xb, xr = rand_fp(f, rng), rand_fp(f, rng), rng.randrange(8)
            cyc.append((1, 1, xr, xa, xb))
            for _ in range(rng.randrange(L)):     # 0 .. L-1 more cycles: start lands at or before completion
                cyc.append((1, 0, xr, xa, xb) if im == 0 else (1, 0, rng.randrange(8), rbits(), rbits()))
        elif k == 2:                  # a reset pulse in the middle of one
            xa, xb, xr = rand_fp(f, rng), rand_fp(f, rng), rng.randrange(8)
            cyc.append((1, 1, xr, xa, xb))
            for _ in range(rng.randrange(L + 1)):
                cyc.append((1, 0, xr, xa, xb))
            cyc.append((0, rng.randrange(2), xr, xa, xb))
        cyc.append((1, 1, rnd, a, b))
        for _ in range(L):
            if im == 0:
                cyc.append((1, 0, rnd, a, b))
            else:                     # registered inputs: anything may happen on the pins
                cyc.append((1, 0, rng.randrange(8), rbits(), rbits()) if rng.randrange(2)
                           else (1, 0, rnd, a, b))
        # at least one idle cycle with the operands still on the pins (so the
        # result is readable with output_mode = 0, input_mode = 0)
        for _ in range(1 + (rng.randrange(3) if rng.randrange(4) == 0 else 0)):
            cyc.append((1, 0, rnd, a, b))
        if rng.randrange(8) == 0:     # a cycle with the pins moved
            cyc.append((1, 0, rng.randrange(8), rbits(), rbits()))
    cyc += [(1, 0, 0, 0, 0)] * 2
    return cyc


def div_seq_model(f: R.Fmt, p: dict, cyc: list):
    """Expected sample per cycle: (complete, z, status) with None = don't
    care, plus the op whose result is being checked (for coverage)."""
    L = int(p["num_cyc"]) - 1 - int(p.get("early_start", 0))
    im, om = int(p.get("input_mode", 1)), int(p.get("output_mode", 1))
    asy = int(p.get("rst_mode", 0)) == 0
    left, op, res, have, bad = 0, None, (0, 0), False, False
    cache = {}

    def ref(o):
        if o not in cache:
            cache[o] = R.div(f, o[1], o[2], o[0])
        return cache[o]

    def reset():
        return 0, None, (0, 0), False, False
    exp = []
    for i, (rst_n, start, rnd, a, b) in enumerate(cyc):
        if i < 2:                     # before the first reset has acted
            exp.append(None)
            left, op, res, have, bad = reset()
            continue
        if asy and not rst_n:
            left, op, res, have, bad = reset()
        moved = im == 0 and op is not None and (rnd, a, b) != op
        comp = int(left == 0)
        if om:
            zz = res
            chk = None if res is None or not have else op
        else:
            ok = comp and have and not bad and not moved
            zz = ref(op) if ok else None
            chk = op if ok else None
        exp.append((comp, zz, chk))
        # the rising edge
        if not rst_n:
            left, op, res, have, bad = reset()
        elif start:
            op, left, bad = (rnd, a, b), L, False
        elif left > 0:
            if moved:
                bad = True
            left -= 1
            if left == 0:
                res = None if bad else ref(op)
                have = True
    return exp


def seq_check(ip: str, params: dict, out_dir) -> dict:
    """DW_fp_div_seq: the clocked protocol driven in Icarus; every completed
    result compared with fpref.div, complete checked every cycle."""
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    xn, xbad = crosscheck.run(300, seed=sum(ip.encode()), quiet=True)
    if xbad:
        return {"spec": "FAIL", "detail": f"reference model disagrees with numpy on {xbad} of {xn}"}
    f = R.Fmt(int(params["sig_width"]), int(params["exp_width"]))
    p = dict(params)
    nc = int(p["num_cyc"])
    if not 3 <= nc <= 2 * f.sig + 3:
        return {"spec": "FAIL", "detail": f"num_cyc {nc} outside the legal 3..2*sig_width+3"}
    rng = random.Random(f"{ip}{sorted(params.items())}")
    ins = [("a", f.w, "fp"), ("b", f.w, "fp"), ("rnd", 3, "rnd")]
    vecs, exhaustive = gen_vectors(ins, f, rng, params)
    ops = [(v["rnd"], v["a"], v["b"]) for v in vecs]
    if exhaustive:
        rng.shuffle(ops)
    cyc = div_seq_stimulus(f, p, ops, rng)
    W = f.w
    with open(out / "vec_in.hex", "w") as fh:
        for rst_n, start, rnd, a, b in cyc:
            fh.write(f"{(rst_n << (2 * W + 4)) | (start << (2 * W + 3)) | (rnd << (2 * W)) | (a << W) | b:x}\n")
    (out / "fp_seq_tb.sv").write_text(_seq_tb(ip, params, W))
    files = [str(x) for x in rtl_files(ip)]
    c = subprocess.run([str(IVERILOG / "iverilog"), "-g2012", "-DSYNTHESIS", "-s", "tb", "-o",
                        str(out / "fp_seq_tb.vvp"), str(out / "fp_seq_tb.sv"), *files],
                       capture_output=True, text=True)
    if c.returncode != 0:
        return {"spec": "FAIL", "detail": "COMPILE ERROR: " + (c.stdout + c.stderr)[-1500:]}
    r = subprocess.run([str(IVERILOG / "vvp"), "-n", str(out / "fp_seq_tb.vvp")], cwd=out,
                       capture_output=True, text=True, timeout=7200)
    lines = (out / "vec_out.hex").read_text().split()
    if len(lines) != len(cyc):
        return {"spec": "FAIL", "detail": f"simulation produced {len(lines)} of {len(cyc)} samples: "
                + (r.stdout + r.stderr)[-800:]}
    exp = div_seq_model(f, p, cyc)
    outs = [("complete", 1), ("z", W), ("status", 8)]
    bad, msgs, checked, seen = 0, [], 0, set()
    for i, (e, line) in enumerate(zip(exp, lines)):
        if e is None:
            continue
        comp, zz, op = e
        got = None if ("x" in line or "z" in line) else _unpack(int(line, 16), outs)
        err = None
        if got is None:
            if zz is not None or not (line[0] in "01"):
                err = f"X/Z output {line}"
        elif got["complete"] != comp:
            err = f"complete {got['complete']} want {comp}"
        elif zz is not None and (got["z"], got["status"]) != zz:
            err = f"z {got['z']:#x} status {got['status']:#x} want z {zz[0]:#x} status {zz[1]:#x}"
        if zz is not None and op is not None and err is None:
            checked += 1
            seen.add(op)
        if err:
            bad += 1
            if len(msgs) < 8:
                rst_n, start, rnd, a, b = cyc[i]
                msgs.append(f"cycle {i} (rst_n={rst_n} start={start} rnd={rnd} a={a:#x} b={b:#x}"
                            f"{'' if op is None else f'; op rnd={op[0]} a={op[1]:#x} b={op[2]:#x}'}): {err}")
    missing = len(set(ops) - seen)
    how = (f"{len(ops)} operations ({'every a, b, rnd combination' if exhaustive else 'directed+random'}), "
           f"{len(cyc)} cycles with aborts, idle gaps, pin changes and reset pulses; "
           f"{checked} result samples compared, complete checked every cycle")
    (out / "fp_check.log").write_text(f"{how}\nmismatches: {bad}\nops never compared: {missing}\n"
                                      + "\n".join(msgs) + "\n")
    if bad:
        return {"spec": "FAIL", "detail": f"{bad} mismatching samples ({how}):\n" + "\n".join(msgs)}
    if missing:
        return {"spec": "FAIL", "detail": f"vacuous: {missing} of {len(set(ops))} operations never compared ({how})"}
    return {"spec": "SIM_PASS",
            "detail": f"{how}; reference cross-checked against numpy on {xn} RNE cases",
            "vectors": len(ops), "exhaustive": exhaustive}
