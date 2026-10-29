#!/usr/bin/env python3
"""Cross-validate the exact reference (fpref.py) against the machine's
native IEEE arithmetic (numpy float16/float32/float64).

Covers round-to-nearest-even only (numpy cannot select a rounding mode),
on those three formats only. Checks result bits (any NaN matches any NaN)
and the flags the hardware exposes: overflow <-> huge, underflow <->
tiny & inexact (IEEE default underflow), invalid <-> invalid, divide <->
divide-by-zero. The other rounding modes and formats rest on the
reference's own construction plus the exhaustive tiny-format RTL runs.

    crosscheck.py [N per op per format]     exit status 1 on any mismatch
"""
from __future__ import annotations

import random
import sys
from fractions import Fraction
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fpref as R  # noqa: E402

FMTS = {np.float16: (10, 5, np.uint16), np.float32: (23, 8, np.uint32),
        np.float64: (52, 11, np.uint64)}


def rand_bits(f: R.Fmt, rng: random.Random) -> int:
    c = rng.randrange(12)
    s = rng.randrange(2)
    if c == 0:
        return f.pack(s, 0, rng.randrange(1 << f.sig))          # subnormal / zero
    if c == 1:
        return f.pack(s, f.efull, rng.choice([0, 1, 1 << (f.sig - 1), rng.randrange(1 << f.sig)]))
    if c == 2:
        return f.pack(s, rng.choice([1, 2, f.efull - 1, f.efull - 2]), rng.randrange(1 << f.sig))
    if c == 3:   # near-cancellation partner pattern / boundary fractions
        return f.pack(s, rng.randrange(1, f.efull), rng.choice([0, (1 << f.sig) - 1, 1]))
    return rng.randrange(1 << f.w)


class Flags:
    def __init__(self):
        self.seen = set()

    def __call__(self, kind, flag):
        self.seen.add(kind)


def native(npt, ut, fn, *xs):
    fl = Flags()
    old = np.seterrcall(fl)
    with np.errstate(all="call"):
        args = [np.array(x, dtype=ut).view(npt)[()] for x in xs]
        r = fn(*args)
    np.seterrcall(old)
    return r, fl.seen


def to_bits(npt, ut, r):
    return int(np.array(r, dtype=npt).view(ut))


def flags_of(st):
    out = set()
    if st & R.HUGE:
        out.add("overflow")
    if (st & R.TINY) and (st & R.INEXACT):
        out.add("underflow")
    if st & R.INVALID:
        out.add("invalid value")
    if st & R.BIT7:
        out.add("divide by zero")
    return out


def run(n: int, seed: int = 754, quiet: bool = False) -> tuple[int, int]:
    """(comparisons, mismatches) for n random operands per op and format."""
    rng = random.Random(seed)
    say = (lambda *a, **k: None) if quiet else print  # noqa: E731
    bad = 0
    total = 0
    for npt, (sig, ew, ut) in FMTS.items():
        f = R.Fmt(sig, ew)
        ops = {
            "add": (2, lambda a, b: a + b, lambda a, b: R.add(f, a, b, 0)),
            "sub": (2, lambda a, b: a - b, lambda a, b: R.add(f, a, b, 0, 1)),
            "mult": (2, lambda a, b: a * b, lambda a, b: R.mult(f, a, b, 0)),
            "div": (2, lambda a, b: a / b, lambda a, b: R.div(f, a, b, 0)),
            "sqrt": (1, lambda a: np.sqrt(a), lambda a: R.sqrt(f, a, 0)),
        }
        for name, (ar, nf, rf) in ops.items():
            for _ in range(n):
                xs = [rand_bits(f, rng) for _ in range(ar)]
                # numpy float16 routes sNaN through float conversions that
                # quieten it without a flag; compare its NaN *values* only
                snan = any(f.decode(x)[0] == "snan" for x in xs)
                r, seen = native(npt, ut, nf, *xs)
                zb, st = rf(*xs)
                total += 1
                rb = to_bits(npt, ut, r)
                isnan = lambda v: f.decode(v)[0] in ("qnan", "snan")  # noqa: E731
                ok = (isnan(rb) and isnan(zb)) or rb == zb
                fok = (snan and npt is np.float16) or seen == flags_of(st)
                if not (ok and fok):
                    bad += 1
                    if bad < 20:
                        say(f"MISMATCH {npt.__name__} {name} {[hex(x) for x in xs]}: "
                              f"numpy {rb:#x} {sorted(seen)} ref {zb:#x} {sorted(flags_of(st))}")
        # fused multiply-add: numpy has none; float16 products and sums are
        # exact in float64 for most operands, so compare when that holds.
        if npt is np.float16:
            for _ in range(n):
                a, b, c = (rand_bits(f, rng) for _ in range(3))
                ks = [f.decode(x) for x in (a, b, c)]
                if any(k[0] not in ("zero", "sub", "norm") for k in ks):
                    continue
                ex = (-1) ** ks[0][1] * ks[0][2] * (-1) ** ks[1][1] * ks[1][2] + (-1) ** ks[2][1] * ks[2][2]
                with np.errstate(all="ignore"):
                    d = np.float64(float(ex))
                if Fraction(float(d)) != ex:
                    continue
                zb, st = R.mac(f, a, b, c, 0)
                with np.errstate(all="ignore"):
                    rb = to_bits(npt, ut, np.float16(d))
                total += 1
                if rb != zb and not (ex == 0):
                    bad += 1
                    say(f"MISMATCH fma16 {a:#x} {b:#x} {c:#x}: numpy {rb:#x} ref {zb:#x}")
        # conversions
        isz = {np.float16: 16, np.float32: 32, np.float64: 64}[npt]
        it = {16: np.int16, 32: np.int32, 64: np.int64}[isz]
        for _ in range(n):
            a = rand_bits(f, rng)
            k, s, v = f.decode(a)
            if k in ("zero", "sub", "norm"):
                x = np.array(a, dtype=ut).view(npt)[()]
                r = np.rint(x)
                if -(2 ** (isz - 1)) <= float(r) < 2 ** (isz - 1):
                    zb, st = R.flt2i(f, isz, a, 0)
                    want = int(r) & ((1 << isz) - 1)
                    total += 1
                    if zb != want:
                        bad += 1
                        say(f"MISMATCH flt2i {npt.__name__} {a:#x}: numpy {want:#x} ref {zb:#x}")
            i = rng.getrandbits(isz)
            iv = i - (1 << isz) if i >> (isz - 1) else i
            with np.errstate(all="ignore"):
                r = npt(it(iv))
            zb, st = R.i2flt(f, isz, 1, i, 0)
            total += 1
            if to_bits(npt, ut, r) != zb:
                bad += 1
                say(f"MISMATCH i2flt {npt.__name__} {iv}: numpy {to_bits(npt, ut, r):#x} ref {zb:#x}")
        # comparisons
        for _ in range(n):
            a, b = rand_bits(f, rng), rand_bits(f, rng)
            x, y = (np.array(v, dtype=ut).view(npt)[()] for v in (a, b))
            with np.errstate(all="ignore"):
                want = (int(x == y), int(x < y), int(x > y), int(np.isnan(x) or np.isnan(y)))
            got = R.cmp(f, a, b, 0)[:4]
            total += 1
            if tuple(got) != want:
                bad += 1
                say(f"MISMATCH cmp {npt.__name__} {a:#x} {b:#x}: numpy {want} ref {got}")
    return total, bad


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 20000
    total, bad = run(n)
    print(f"crosscheck: {total} comparisons, {bad} mismatches")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
