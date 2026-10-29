"""Exact reference for the fixed-point math family (doc/families/fxp.md).

Formats (n = op_width / a_width):
  DW_exp2     x = a / 2^n in [0, 1);         E = 2^x * 2^(n-1)      (z / 2^(n-1) in [1, 2))
  DW_log2     u = (a | 2^(n-1)) / 2^(n-1);   E = log2(u) * 2^n      (z / 2^n in [0, 1))
  DW_ln       u as for log2;                 E = ln(u) * 2^n
  DW_inv_sqrt x = a / 2^n;                   b = largest n-bit b with b^2 a <= 2^(3n-2),
                                             t = (a < 2^(n-2))
  DW_sincos   theta = 2 pi A / 2^n;          E = sin/cos(theta) * 2^(m-2)
                                             (WAVE two's complement, m = WAVE_width)

exp2/log2/ln contract (faithful): |z - E| < 1. E is irrational except for
a = 0 (exp2: E = 2^(n-1)) and u = 1 (log: E = 0), so the contract is
z in {floor(E), floor(E) + 1}, or z = E in the exact cases.

floor(E) is certified: E is computed with Python's decimal module, whose
ln/exp/division are correctly rounded (relative error <= 0.5 * 10^(1-P) per
operation). The few operations here accumulate less than eps =
(2^n + E) * 10^(3-P) absolute error (a 100x margin). If [E - eps, E + eps]
contains an integer, the precision is raised (P = 40, 80, 160, 320) until
it does not, so floor(E) is never a guess. inv_sqrt is pure integer
arithmetic.
"""
from __future__ import annotations

import math
from decimal import Decimal, localcontext

_PRECS = (40, 80, 160, 320)
_LN2 = {}


def _ln2(p):
    if p not in _LN2:
        with localcontext() as c:
            c.prec = p
            _LN2[p] = Decimal(2).ln()
    return _LN2[p]


def _certified_floor(fn, n):
    """fn(prec) -> Decimal approximation of E (>= 0, error <= eps)."""
    for p in _PRECS:
        with localcontext() as c:
            c.prec = p
            e = fn(p)
            eps = (Decimal(2) ** n + e) * (Decimal(10) ** (3 - p))
            lo, hi = math.floor(e - eps), math.floor(e + eps)
        if lo == hi:
            return lo
    raise ArithmeticError(f"floor(E) undecidable at {_PRECS[-1]} digits")


def exp2_floor(n: int, a: int) -> int:
    if a == 0:
        return 1 << (n - 1)        # exact

    def f(p):
        return (Decimal(a) / Decimal(2 ** n) * _ln2(p)).exp() * Decimal(2 ** (n - 1))
    return _certified_floor(f, n)


def log_floor(n: int, a: int, base2: bool) -> int:
    m = a | (1 << (n - 1))
    if m == 1 << (n - 1):
        return 0                   # exact

    def f(p):
        v = (Decimal(m) / Decimal(2 ** (n - 1))).ln()
        if base2:
            v = v / _ln2(p)
        return v * Decimal(2 ** n)
    return _certified_floor(f, n)


def exp2_check(n: int, a: int, z: int):
    """(ok, wanted) under the faithful contract."""
    if a == 0:
        w = 1 << (n - 1)
        return z == w, f"{w:#x} (exact)"
    fl = exp2_floor(n, a)
    return z in (fl, fl + 1), f"{fl:#x} or {fl + 1:#x}"


def log_check(n: int, a: int, z: int, base2: bool):
    if (a | (1 << (n - 1))) == (1 << (n - 1)):
        return z == 0, "0x0 (exact)"
    fl = log_floor(n, a, base2)
    return z in (fl, fl + 1), f"{fl:#x} or {fl + 1:#x}"


def inv_sqrt(n: int, a: int):
    """(b, t): exact."""
    top = (1 << n) - 1
    if a == 0:
        b = top
    else:
        b = min(math.isqrt((1 << (3 * n - 2)) // a), top)
    return b, int(a < (1 << (n - 2)))


_PI = {}


def _atan_inv(k: int) -> Decimal:
    """atan(1/k), k >= 2, by its alternating series (current context); the
    series stops once a term is below 10^-(prec+5), far below the result's
    rounding error."""
    x2, term, s, n, sign = Decimal(1) / (k * k), Decimal(1) / k, Decimal(0), 1, 1
    lim = Decimal(10) ** (-_prec() - 5)
    while term / n >= lim:
        s += sign * term / n
        term *= x2
        n += 2
        sign = -sign
    return s


def _prec() -> int:
    from decimal import getcontext
    return getcontext().prec


def _pi(p):
    if p not in _PI:
        with localcontext() as c:
            c.prec = p + 10
            _PI[p] = 16 * _atan_inv(5) - 4 * _atan_inv(239)
    return _PI[p]


def _sin_cos(phi: Decimal):
    """(sin, cos) of 0 <= phi < 2 by Taylor series (current context)."""
    s, c, term, k = Decimal(0), Decimal(0), Decimal(1), 0
    lim = Decimal(10) ** (-_prec() - 3)
    while True:                       # term = phi^k / k!
        if k % 4 == 0:
            c += term
        elif k % 4 == 1:
            s += term
        elif k % 4 == 2:
            c -= term
        else:
            s -= term
        k += 1
        term = term * phi / k
        if term < lim:
            return s, c


def sincos_floor(n: int, m: int, a: int, cos_: int) -> tuple[int, bool]:
    """(floor(E), exact) for DW_sincos; exact when theta is a multiple of pi/2."""
    f = m - 2
    q = (a >> (n - 2)) & 3
    r = a & ((1 << (n - 2)) - 1)
    qs = (q + cos_) & 3
    if r == 0:                       # sin(q pi/2): 0, 1, 0, -1
        e = (0, 1, 0, -1)[qs] << f
        return e, True
    for p in _PRECS:
        with localcontext() as c:
            c.prec = p
            phi = _pi(p) / 2 * Decimal(r) / Decimal(2 ** (n - 2))
            sn, cs = _sin_cos(phi)
            v = cs if qs & 1 else sn
            e = (-v if qs & 2 else v) * Decimal(2 ** f)
            eps = Decimal(2 ** f) * (Decimal(10) ** (5 - p))
            lo, hi = math.floor(e - eps), math.floor(e + eps)
        if lo == hi:
            return lo, False
    raise ArithmeticError(f"floor(E) undecidable at {_PRECS[-1]} digits")


def sincos_check(n: int, m: int, a: int, cos_: int, wave: int):
    """(ok, wanted): WAVE (m-bit two's complement) under the faithful contract."""
    w = wave - (1 << m) if wave >> (m - 1) else wave
    fl, exact = sincos_floor(n, m, a, cos_)
    if exact:
        return w == fl, f"{fl} (exact)"
    return w in (fl, fl + 1), f"{fl} or {fl + 1}"


def selfcheck(rng, count=300) -> int:
    """Independent sanity checks; returns the number of failures.

    - floor(E) against double-precision math (agreement within 1, which is
      all a double can promise here; this only catches gross model errors);
    - inv_sqrt b against the defining inequality b^2 a <= C < (b+1)^2 a.
    """
    bad = 0
    for _ in range(count):
        n = rng.randrange(2, 31)
        a = rng.randrange(1 << n)
        if abs(exp2_floor(n, a) - math.floor(2 ** (a / 2 ** n) * 2 ** (n - 1))) > 1:
            bad += 1
        m = a | (1 << (n - 1))
        if m != 1 << (n - 1):
            u = m / 2 ** (n - 1)
            bad += abs(log_floor(n, a, True) - math.floor(math.log2(u) * 2 ** n)) > 1
            bad += abs(log_floor(n, a, False) - math.floor(math.log(u) * 2 ** n)) > 1
        b, _ = inv_sqrt(n, a)
        c = 1 << (3 * n - 2)
        if a and b < (1 << n) - 1:
            bad += not (b * b * a <= c < (b + 1) * (b + 1) * a)
        if n >= 2:
            mw = rng.randrange(2, 40)
            for cs in (0, 1):
                th = 2 * math.pi * a / 2 ** n
                d = math.floor((math.cos(th) if cs else math.sin(th)) * 2 ** (mw - 2))
                bad += abs(sincos_floor(n, mw, a, cs)[0] - d) > 1
    return bad
