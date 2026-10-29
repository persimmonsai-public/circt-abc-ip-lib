"""Exact reference model for the DW_fp_* blocks (IEEE 754-2019 binary
arithmetic at any sig_width/exp_width), written from the standard with
fractions.Fraction. Independent of the RTL: no shared structure, every
result is the exact real result rounded once.

Conventions (see doc/families/fp.md; the library-defined ones are marked
there):
  rnd     0 RNE, 1 toward zero, 2 toward +inf, 3 toward -inf,
          4 nearest, ties away from zero ("up"), 5 away from zero,
          6/7 reserved -> behave like 0
  status  bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact,
          6 huge_int (flt2i), 7 divide-by-zero (div, recip) /
          "z is operand a" (cmp)
  NaN out canonical quiet NaN: sign 0, exponent all ones, fraction MSB 1
  tiny    nonzero exact result whose rounding to precision p with an
          unbounded exponent is below the minimum normal (IEEE "after
          rounding" tininess); set whether or not the result is exact
"""
from __future__ import annotations

from fractions import Fraction
from math import isqrt

RNE, RTZ, RUP, RDN, RNA, RAW = range(6)
ZERO, INF, INVALID, TINY, HUGE, INEXACT, HUGEINT, BIT7 = (1 << i for i in range(8))


class Fmt:
    def __init__(self, sig: int, exp: int):
        self.sig, self.exp = sig, exp
        self.w = sig + exp + 1
        self.bias = (1 << (exp - 1)) - 1
        self.emin = 1 - self.bias            # unbiased exponent of MinNorm
        self.emax = self.bias
        self.efull = (1 << exp) - 1          # all-ones exponent field
        self.qnan = (self.efull << sig) | (1 << (sig - 1))
        self.minnorm = Fraction(2) ** self.emin
        self.maxnorm = (2 - Fraction(1, 1 << sig)) * Fraction(2) ** self.emax

    def pack(self, s, e, f):
        return (s << (self.w - 1)) | (e << self.sig) | f

    def inf(self, s):
        return self.pack(s, self.efull, 0)

    def zero(self, s):
        return self.pack(s, 0, 0)

    def decode(self, x):
        """(kind, sign, |value|) with kind in zero/sub/norm/inf/qnan/snan."""
        s = (x >> (self.w - 1)) & 1
        e = (x >> self.sig) & self.efull
        f = x & ((1 << self.sig) - 1)
        if e == self.efull:
            if f == 0:
                return "inf", s, None
            return ("qnan" if f >> (self.sig - 1) else "snan"), s, None
        if e == 0:
            if f == 0:
                return "zero", s, Fraction(0)
            return "sub", s, Fraction(f) * Fraction(2) ** (self.emin - self.sig)
        return "norm", s, Fraction(f + (1 << self.sig)) * Fraction(2) ** (e - self.bias - self.sig)


def _mode(rnd):
    return RNE if rnd >= 6 else rnd


def _floor_log2(x: Fraction) -> int:
    e = x.numerator.bit_length() - x.denominator.bit_length()
    if Fraction(2) ** e > x:
        e -= 1
    return e


def round_int(q: Fraction, mode: int, s: int) -> int:
    """Round the non-negative magnitude q to an integer (sign s for directed modes)."""
    fl = q.numerator // q.denominator
    rem = q - fl
    if rem == 0:
        return fl
    half = Fraction(1, 2)
    if mode == RNE:
        return fl + (1 if rem > half or (rem == half and fl & 1) else 0)
    if mode == RTZ:
        return fl
    if mode == RUP:
        return fl + (0 if s else 1)
    if mode == RDN:
        return fl + (1 if s else 0)
    if mode == RNA:
        return fl + (1 if rem >= half else 0)
    return fl + 1                                   # RAW


def round_fmt(fmt: Fmt, s: int, x: Fraction, rnd: int, zero_sign=None):
    """Round the exact magnitude x >= 0 with sign s. Returns (bits, status)."""
    mode = _mode(rnd)
    if x == 0:
        return fmt.zero(s if zero_sign is None else zero_sign), ZERO
    e = _floor_log2(x)
    st = 0
    # tininess after rounding (unbounded exponent)
    if e < fmt.emin:
        r = round_int(x / Fraction(2) ** (e - fmt.sig), mode, s)
        if r * Fraction(2) ** (e - fmt.sig) < fmt.minnorm:
            st |= TINY
    q = Fraction(2) ** (max(e, fmt.emin) - fmt.sig)
    r = round_int(x / q, mode, s)
    v = r * q
    if v > fmt.maxnorm:
        to_inf = {RNE: 1, RTZ: 0, RUP: 1 - s, RDN: s, RNA: 1, RAW: 1}[mode]
        st |= HUGE | INEXACT
        if to_inf:
            return fmt.inf(s), st | INF
        return fmt.pack(s, fmt.efull - 1, (1 << fmt.sig) - 1), st
    if v != x:
        st |= INEXACT
    if v == 0:
        return fmt.zero(s), st | ZERO
    ev = _floor_log2(v)
    if ev < fmt.emin:
        return fmt.pack(s, 0, int(v / Fraction(2) ** (fmt.emin - fmt.sig))), st
    f = int(v / Fraction(2) ** (ev - fmt.sig)) - (1 << fmt.sig)
    return fmt.pack(s, ev + fmt.bias, f), st


def _signed(kind, s, v):
    return -v if s else v


def _nan(fmt, invalid):
    return fmt.qnan, (INVALID if invalid else 0)


def add(fmt: Fmt, a: int, b: int, rnd: int, sub: int = 0):
    ka, sa, va = fmt.decode(a)
    kb, sb, vb = fmt.decode(b)
    sb ^= sub
    if ka in ("qnan", "snan") or kb in ("qnan", "snan"):
        return _nan(fmt, "snan" in (ka, kb))
    if ka == "inf" and kb == "inf":
        if sa != sb:
            return _nan(fmt, True)
        return fmt.inf(sa), INF
    if ka == "inf":
        return fmt.inf(sa), INF
    if kb == "inf":
        return fmt.inf(sb), INF
    x = _signed(ka, sa, va) + _signed(kb, sb, vb)
    if x == 0:
        zs = sa if sa == sb else int(_mode(rnd) == RDN)
        return round_fmt(fmt, zs, Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def mult(fmt, a, b, rnd):
    ka, sa, va = fmt.decode(a)
    kb, sb, vb = fmt.decode(b)
    s = sa ^ sb
    if ka in ("qnan", "snan") or kb in ("qnan", "snan"):
        return _nan(fmt, "snan" in (ka, kb))
    if (ka == "inf" and kb == "zero") or (ka == "zero" and kb == "inf"):
        return _nan(fmt, True)
    if "inf" in (ka, kb):
        return fmt.inf(s), INF
    return round_fmt(fmt, s, va * vb, rnd)


def div(fmt, a, b, rnd):
    ka, sa, va = fmt.decode(a)
    kb, sb, vb = fmt.decode(b)
    s = sa ^ sb
    if ka in ("qnan", "snan") or kb in ("qnan", "snan"):
        return _nan(fmt, "snan" in (ka, kb))
    if (ka == "inf" and kb == "inf") or (ka == "zero" and kb == "zero"):
        return _nan(fmt, True)
    if ka == "inf":
        return fmt.inf(s), INF
    if kb == "inf":
        return fmt.zero(s), ZERO
    if kb == "zero":
        return fmt.inf(s), INF | BIT7
    return round_fmt(fmt, s, va / vb, rnd)


def recip(fmt, a, rnd):
    return div(fmt, fmt.pack(0, fmt.bias, 0), a, rnd)


def sqrt(fmt, a, rnd):
    ka, sa, va = fmt.decode(a)
    if ka in ("qnan", "snan"):
        return _nan(fmt, ka == "snan")
    if ka == "zero":
        return fmt.zero(sa), ZERO
    if sa:
        return _nan(fmt, True)
    if ka == "inf":
        return fmt.inf(0), INF
    # sqrt(va) to well over p+2 bits: va = n / d; scale by 4^k
    k = fmt.sig + 8 + max(0, -_floor_log2(va))
    scaled = va * Fraction(4) ** k
    n = scaled.numerator // scaled.denominator
    assert n * scaled.denominator == scaled.numerator  # va is dyadic
    r = isqrt(n)
    if r * r == n:
        x = Fraction(r, 2 ** k)
    else:   # strictly inside (r, r+1): no rounding boundary there
        x = Fraction(2 * r + 1, 2 ** (k + 1))
    return round_fmt(fmt, 0, x, rnd)


def mac(fmt, a, b, c, rnd):
    """Fused: (a*b)+c rounded once."""
    ka, sa, va = fmt.decode(a)
    kb, sb, vb = fmt.decode(b)
    kc, sc, vc = fmt.decode(c)
    sp = sa ^ sb
    nans = [k for k in (ka, kb, kc) if k in ("qnan", "snan")]
    zinf = (ka == "inf" and kb == "zero") or (ka == "zero" and kb == "inf")
    if nans or zinf:
        return _nan(fmt, "snan" in nans or zinf)
    pinf = "inf" in (ka, kb)
    if pinf and kc == "inf" and sp != sc:
        return _nan(fmt, True)
    if pinf:
        return fmt.inf(sp), INF
    if kc == "inf":
        return fmt.inf(sc), INF
    x = _signed(None, sp, va * vb) + _signed(None, sc, vc)
    if x == 0:
        pz = va * vb == 0
        zs = sp if (pz and kc == "zero" and sp == sc) else int(_mode(rnd) == RDN)
        return round_fmt(fmt, zs, Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def dp2(fmt, a, b, c, d, rnd):
    """Fused: (a*b)+(c*d) rounded once."""
    k = [fmt.decode(x) for x in (a, b, c, d)]
    kinds = [t[0] for t in k]
    nans = [x for x in kinds if x in ("qnan", "snan")]
    zi1 = {kinds[0], kinds[1]} == {"inf", "zero"}
    zi2 = {kinds[2], kinds[3]} == {"inf", "zero"}
    if nans or zi1 or zi2:
        return _nan(fmt, "snan" in nans or zi1 or zi2)
    s1, s2 = k[0][1] ^ k[1][1], k[2][1] ^ k[3][1]
    i1, i2 = "inf" in kinds[:2], "inf" in kinds[2:]
    if i1 and i2 and s1 != s2:
        return _nan(fmt, True)
    if i1 or i2:
        return fmt.inf(s1 if i1 else s2), INF
    x = _signed(None, s1, k[0][2] * k[1][2]) + _signed(None, s2, k[2][2] * k[3][2])
    if x == 0:
        return round_fmt(fmt, s1 if s1 == s2 else int(_mode(rnd) == RDN), Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def sum3(fmt, a, b, c, rnd):
    """Fused: a+b+c rounded once."""
    k = [fmt.decode(x) for x in (a, b, c)]
    kinds = [t[0] for t in k]
    nans = [x for x in kinds if x in ("qnan", "snan")]
    if nans:
        return _nan(fmt, "snan" in nans)
    infs = {t[1] for t in k if t[0] == "inf"}
    if len(infs) == 2:
        return _nan(fmt, True)
    if infs:
        return fmt.inf(infs.pop()), INF
    x = sum(_signed(None, t[1], t[2]) for t in k)
    if x == 0:
        signs = {t[1] for t in k}
        zs = signs.pop() if len(signs) == 1 else int(_mode(rnd) == RDN)
        return round_fmt(fmt, zs, Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def sum_n(fmt, xs, rnd):
    """Fused: sum of the operands xs (sum4), rounded once. An exact zero is
    -0 only when every operand is -0 or rnd = 3 (as sum3)."""
    k = [fmt.decode(x) for x in xs]
    kinds = [t[0] for t in k]
    nans = [x for x in kinds if x in ("qnan", "snan")]
    if nans:
        return _nan(fmt, "snan" in nans)
    infs = {t[1] for t in k if t[0] == "inf"}
    if len(infs) == 2:
        return _nan(fmt, True)
    if infs:
        return fmt.inf(infs.pop()), INF
    x = sum(_signed(None, t[1], t[2]) for t in k)
    if x == 0:
        signs = {t[1] for t in k}
        zs = signs.pop() if len(signs) == 1 else int(_mode(rnd) == RDN)
        return round_fmt(fmt, zs, Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def sum4(fmt, a, b, c, d, rnd):
    return sum_n(fmt, (a, b, c, d), rnd)


def dot_n(fmt, xs, rnd):
    """Fused: x0*x1 + x2*x3 + ... (dp3, dp4), the exact sum of the exact
    products rounded once. Any 0 * inf product, or +inf and -inf products
    together, is invalid (0 * inf even next to a NaN). An exact zero takes
    the products' common sign when they all agree, else +0 (-0 when
    rnd = 3)."""
    k = [fmt.decode(x) for x in xs]
    kinds = [t[0] for t in k]
    pairs = [(k[i], k[i + 1]) for i in range(0, len(k), 2)]
    nans = [x for x in kinds if x in ("qnan", "snan")]
    zi = any({p[0][0], p[1][0]} == {"inf", "zero"} for p in pairs)
    if nans or zi:
        return _nan(fmt, "snan" in nans or zi)
    sg = [p[0][1] ^ p[1][1] for p in pairs]
    infs = {s for p, s in zip(pairs, sg) if "inf" in (p[0][0], p[1][0])}
    if len(infs) == 2:
        return _nan(fmt, True)
    if infs:
        return fmt.inf(infs.pop()), INF
    x = sum(_signed(None, s, p[0][2] * p[1][2]) for p, s in zip(pairs, sg))
    if x == 0:
        zs = sg[0] if len(set(sg)) == 1 else int(_mode(rnd) == RDN)
        return round_fmt(fmt, zs, Fraction(0), rnd)
    return round_fmt(fmt, int(x < 0), abs(x), rnd)


def dp3(fmt, a, b, c, d, e, f, rnd):
    return dot_n(fmt, (a, b, c, d, e, f), rnd)


def dp4(fmt, a, b, c, d, e, f, g, h, rnd):
    return dot_n(fmt, (a, b, c, d, e, f, g, h), rnd)


def square(fmt, a, rnd):
    """a * a, rounded once (the sign of a finite or infinite result is +)."""
    k, s, v = fmt.decode(a)
    if k in ("qnan", "snan"):
        return _nan(fmt, k == "snan")
    if k == "inf":
        return fmt.inf(0), INF
    return round_fmt(fmt, 0, v * v, rnd)


def invsqrt(fmt, a, rnd):
    """1 / sqrt(a), correctly rounded (IEEE 754-2019 rSqrt). rSqrt(+-0) =
    +inf with divide-by-zero (status bit 7), rSqrt(+inf) = +0, negative
    (including -inf) -> NaN with invalid."""
    ka, sa, va = fmt.decode(a)
    if ka in ("qnan", "snan"):
        return _nan(fmt, ka == "snan")
    if ka == "zero":
        return fmt.inf(0), INF | BIT7
    if sa:
        return _nan(fmt, True)
    if ka == "inf":
        return fmt.zero(0), ZERO
    # sqrt(4^k / va) to well over p+2 bits; 4^k / va is rational, so take
    # its floor: isqrt(floor(X)) = floor(sqrt(X)), and sqrt(X) is an integer
    # only if X is an integer perfect square.
    e = _floor_log2(va)
    k = fmt.sig + 8 + max(0, e // 2 + 2)
    X = Fraction(4) ** k / va
    n = X.numerator // X.denominator
    r = isqrt(n)
    if r * r == n and n * X.denominator == X.numerator:
        x = Fraction(r, 2 ** k)
    else:   # strictly inside (r, r+1): no rounding boundary there
        x = Fraction(2 * r + 1, 2 ** (k + 1))
    return round_fmt(fmt, 0, x, rnd)


def cmp(fmt, a, b, zctr):
    """(aeqb, altb, agtb, unordered, z0, z1, status0, status1)."""
    ka, sa, va = fmt.decode(a)
    kb, sb, vb = fmt.decode(b)
    nan = lambda k: k in ("qnan", "snan")  # noqa: E731
    inv = INVALID if ("snan" in (ka, kb)) else 0
    if nan(ka) or nan(kb):
        eq = lt = gt = 0
        un = 1
    else:
        def key(k, s, v):        # infinities order outside every finite value
            if k == "inf":
                return (-1 if s else 1, 0)
            return (0, -v if s else v)
        A, B = key(ka, sa, va), key(kb, sb, vb)
        lt, gt = int(A < B), int(A > B)
        eq, un = int(not lt and not gt), 0
    swap = gt if zctr == 0 else lt
    z0, z1 = (b, a) if swap else (a, b)

    def st(z, from_a):
        k = fmt.decode(z)[0]
        return (ZERO if k == "zero" else 0) | (INF if k == "inf" else 0) | inv | (BIT7 if from_a else 0)
    return eq, lt, gt, un, z0, z1, st(z0, not swap), st(z1, swap)


def flt2i(fmt, isize, a, rnd):
    k, s, v = fmt.decode(a)
    imax, imin = (1 << (isize - 1)) - 1, -(1 << (isize - 1))
    msk = (1 << isize) - 1
    if k in ("qnan", "snan"):
        return imax & msk, INVALID
    if k == "inf":
        return (imin if s else imax) & msk, INVALID | HUGEINT
    r = round_int(v, _mode(rnd), s)
    val = -r if s else r
    if val > imax or val < imin:
        return (imin if s else imax) & msk, INVALID | HUGEINT
    st = (INEXACT if r != v else 0) | (ZERO if val == 0 else 0)
    return val & msk, st


def i2flt(fmt, isize, isign, a, rnd):
    x = a - (1 << isize) if (isign and a >> (isize - 1)) else a
    if x == 0:
        return fmt.zero(0), ZERO
    return round_fmt(fmt, int(x < 0), Fraction(abs(x)), rnd)


# ------------------------------------------------------------ transcendentals
# Accuracy contract (library-defined): faithful rounding. z must be one of
# the two floating-point neighbours of the exact result (the exact result
# itself when representable); see doc/families/fp.md for the flag contract.
from decimal import Decimal, localcontext  # noqa: E402


def _exp_value(fmt, x: Fraction, base2: bool):
    """Exact value (Fraction) when it is rational, else a 120-digit
    approximation; None/'big' outside the representable range."""
    l2 = x if base2 else None
    lim_hi, lim_lo = fmt.emax + 2, fmt.emin - fmt.sig - 2
    if not base2:
        l2 = x * Fraction(1442695040888963407359924681, 10 ** 27)   # ~ x*log2(e), range test only
    if l2 > lim_hi:
        return "big"
    if l2 < lim_lo:
        return "small"
    if base2 and x.denominator == 1:
        return Fraction(2) ** int(x), True
    if not base2 and x == 0:
        return Fraction(1), True
    with localcontext() as ctx:
        ctx.prec = 120
        dx = Decimal(x.numerator) / Decimal(x.denominator)
        d = (Decimal(2) ** dx) if base2 else dx.exp()
    return Fraction(d), False


def exp_check(fmt, a, z, st, base2=True):
    """(ok, description of what was allowed)."""
    k, s, v = fmt.decode(a)
    if k in ("qnan", "snan"):
        want = {(fmt.qnan, INVALID if k == "snan" else 0)}
        return (z, st) in want, f"NaN {want}"
    if k == "inf":
        want = (fmt.zero(0), ZERO) if s else (fmt.inf(0), INF)
        return (z, st) == want, f"{want}"
    x = -v if s else v
    r = _exp_value(fmt, x, base2)
    if r == "big":
        lo, hi, exact = fmt.pack(0, fmt.efull - 1, (1 << fmt.sig) - 1), fmt.inf(0), False
    elif r == "small":
        lo, hi, exact = fmt.zero(0), fmt.pack(0, 0, 1), False
    else:
        val, isexact = r
        lo, sl = round_fmt(fmt, 0, val, RDN)
        hi, _ = round_fmt(fmt, 0, val, RUP)
        exact = isexact and not (sl & INEXACT)
    ok = z in (lo, hi)
    kz, _, vz = fmt.decode(z)
    want_st = 0
    if kz == "zero":
        want_st |= ZERO
    if kz == "inf":
        want_st |= INF | HUGE
    if not exact:
        want_st |= INEXACT
    tiny_any = kz == "norm" and vz == fmt.minnorm
    if kz in ("zero", "sub"):
        want_st |= TINY
    ok = ok and (st & ~TINY if tiny_any else st) == (want_st & ~TINY if tiny_any else want_st)
    return ok, f"z in {{{lo:#x}, {hi:#x}}} status {want_st:#x}{' (tiny free)' if tiny_any else ''}"


def _log_value(fmt, x: Fraction, base2: bool):
    """(value, exact): log2/ln of x > 0 as a Fraction -- exact when it is
    rational (log2 of a power of two, ln 1), else a 120-digit decimal
    approximation (relative error ~1e-118, so the neighbours below are
    never in doubt for these formats)."""
    if base2 and x.numerator & (x.numerator - 1) == 0 and x.denominator & (x.denominator - 1) == 0:
        return Fraction(x.numerator.bit_length() - x.denominator.bit_length()), True
    if x == 1:
        return Fraction(0), True
    with localcontext() as ctx:
        ctx.prec = 120
        d = (Decimal(x.numerator) / Decimal(x.denominator)).ln()
        if base2:
            d = d / Decimal(2).ln()
    return Fraction(d), False


def log_check(fmt, a, z, st, base2=True):
    """(ok, description) under the faithful contract for DW_fp_log2 / DW_fp_ln.
    Specials: log(+-0) = -inf with divide-by-zero (BIT7) and INF; log(+inf) =
    +inf; NaN or a < 0 -> qNaN, INVALID for sNaN or a < 0."""
    k, s, v = fmt.decode(a)
    if k in ("qnan", "snan"):
        want = (fmt.qnan, INVALID if k == "snan" else 0)
        return (z, st) == want, f"NaN {want}"
    if k == "zero":
        want = (fmt.inf(1), INF | BIT7)
        return (z, st) == want, f"{want}"
    if s:
        want = (fmt.qnan, INVALID)
        return (z, st) == want, f"{want}"
    if k == "inf":
        want = (fmt.inf(0), INF)
        return (z, st) == want, f"{want}"
    val, exact = _log_value(fmt, v, base2)
    sg = 1 if val < 0 else 0
    lo, sl = round_fmt(fmt, sg, abs(val), RTZ)
    hi, _ = round_fmt(fmt, sg, abs(val), RAW)
    exact = exact and not (sl & INEXACT)
    ok = z in (lo, hi) if not exact else z == lo
    kz, _, vz = fmt.decode(z)
    want_st = 0
    if kz == "zero":
        want_st |= ZERO
    if not exact:
        want_st |= INEXACT
    tiny_any = kz == "norm" and vz == fmt.minnorm
    if kz in ("zero", "sub") and not exact:
        want_st |= TINY
    m = ~TINY if tiny_any else ~0
    ok = ok and (st & m) == (want_st & m)
    return ok, f"z in {{{lo:#x}, {hi:#x}}} status {want_st:#x}{' (tiny free)' if tiny_any else ''}"


_PI120 = None


def _pi120() -> Decimal:
    """pi to ~130 digits (Machin's formula, alternating series)."""
    global _PI120
    if _PI120 is None:
        with localcontext() as ctx:
            ctx.prec = 140

            def at(k):
                x2, term, s, n, sg = Decimal(1) / (k * k), Decimal(1) / k, Decimal(0), 1, 1
                while term / n > Decimal(10) ** -145:
                    s += sg * term / n
                    term *= x2
                    n += 2
                    sg = -sg
                return s
            _PI120 = 16 * at(5) - 4 * at(239)
    return _PI120


def sincos_pi_check(fmt, a, sin_cos, z, st):
    """(ok, description) for DW_fp_sincos with pi_multiple = 1: z = sin(pi a)
    or cos(pi a) under the faithful contract. Exact (2a an integer): 0 or
    +-1; sin(pi n) = 0 with the sign of a, cos(pi (n + 1/2)) = +0.
    NaN -> qNaN (INVALID for sNaN), +-inf -> qNaN with INVALID."""
    k, s, v = fmt.decode(a)
    if k in ("qnan", "snan"):
        want = (fmt.qnan, INVALID if k == "snan" else 0)
        return (z, st) == want, f"NaN {want}"
    if k == "inf":
        want = (fmt.qnan, INVALID)
        return (z, st) == want, f"{want}"
    r = v % 2                                   # |a| mod 2, exact
    n = int(r + Fraction(1, 2))                 # nearest integer, ties up
    t = r - n                                   # [-1/2, 1/2)
    w = abs(t) if not sin_cos else Fraction(1, 2) - abs(t)
    sg = (n & 1) if sin_cos else (s ^ (n & 1) ^ (1 if t < 0 else 0))
    if w == 0:
        zs = 0 if sin_cos else s
        want = (fmt.zero(zs), ZERO)
        return (z, st) == want, f"{want} (exact)"
    if w == Fraction(1, 2):
        want = (fmt.pack(sg, fmt.bias, 0), 0)
        return (z, st) == want, f"{want} (exact)"
    with localcontext() as ctx:
        ctx.prec = 125
        x = _pi120() * Decimal(w.numerator) / Decimal(w.denominator)
        acc, term, i = Decimal(0), x, 1          # sin(x) = x - x^3/3! + ...
        while abs(term) > abs(acc) * Decimal(10) ** -130 or i == 1:
            acc += term
            term = -term * x * x / ((i + 1) * (i + 2))
            i += 2
    val = Fraction(acc)
    lo, sl = round_fmt(fmt, sg, val, RTZ)
    hi, _ = round_fmt(fmt, sg, val, RAW)
    ok = z in (lo, hi)
    kz, _, vz = fmt.decode(z)
    want_st = INEXACT | (ZERO if kz == "zero" else 0)
    tiny_any = kz == "norm" and vz == fmt.minnorm
    if kz in ("zero", "sub"):
        want_st |= TINY
    m = ~TINY if tiny_any else ~0
    ok = ok and (st & m) == (want_st & m)
    return ok, f"z in {{{lo:#x}, {hi:#x}}} status {want_st:#x}{' (tiny free)' if tiny_any else ''}"


_PI600 = None


def _pi600() -> Decimal:
    """pi to ~610 digits (Machin), for reducing radian arguments up to 2^1024."""
    global _PI600
    if _PI600 is None:
        with localcontext() as ctx:
            ctx.prec = 620

            def at(k):
                x2, term, s, n, sg = Decimal(1) / (k * k), Decimal(1) / k, Decimal(0), 1, 1
                while term / n > Decimal(10) ** -625:
                    s += sg * term / n
                    term *= x2
                    n += 2
                    sg = -sg
                return s
            _PI600 = 16 * at(5) - 4 * at(239)
    return _PI600


def sincos_rad_check(fmt, a, sin_cos, z, st):
    """(ok, description) for DW_fp_sincos with pi_multiple = 0: z = sin(a) or
    cos(a) (radians) under the faithful contract. Exact only for a = +-0:
    sin = +-0, cos = 1. NaN / +-inf as sincos_pi_check."""
    k, s, v = fmt.decode(a)
    if k in ("qnan", "snan"):
        want = (fmt.qnan, INVALID if k == "snan" else 0)
        return (z, st) == want, f"NaN {want}"
    if k == "inf":
        want = (fmt.qnan, INVALID)
        return (z, st) == want, f"{want}"
    if k == "zero":
        want = (fmt.pack(0, fmt.bias, 0), 0) if sin_cos else (fmt.zero(s), ZERO)
        return (z, st) == want, f"{want} (exact)"
    with localcontext() as ctx:
        ctx.prec = 600
        x = Decimal(v.numerator) / Decimal(v.denominator)
        h = _pi600() / 2
        q = int((x / h).to_integral_value())       # nearest multiple of pi/2
        y = x - q * h                              # |y| <= pi/4, ~290+ correct digits
        qs = (q + (1 if sin_cos else 0)) % 4       # sin(x) = sin(q h + y)
        # sin(q*pi/2 + y): q mod 4 -> sin y, cos y, -sin y, -cos y
        s_, c_, term, i = Decimal(0), Decimal(0), Decimal(1), 0
        while True:
            if i % 4 == 0:
                c_ += term
            elif i % 4 == 1:
                s_ += term
            elif i % 4 == 2:
                c_ -= term
            else:
                s_ -= term
            i += 1
            term = term * y / i
            if abs(term) < Decimal(10) ** -590:
                break
        val = (s_, c_, -s_, -c_)[qs]
        if s and not sin_cos:
            val = -val
    val = Fraction(val)
    sg = 1 if val < 0 else 0
    lo, _ = round_fmt(fmt, sg, abs(val), RTZ)
    hi, _ = round_fmt(fmt, sg, abs(val), RAW)
    ok = z in (lo, hi)
    kz, _, vz = fmt.decode(z)
    want_st = INEXACT | (ZERO if kz == "zero" else 0)
    tiny_any = kz == "norm" and vz == fmt.minnorm
    if kz in ("zero", "sub"):
        want_st |= TINY
    m = ~TINY if tiny_any else ~0
    ok = ok and (st & m) == (want_st & m)
    return ok, f"z in {{{lo:#x}, {hi:#x}}} status {want_st:#x}{' (tiny free)' if tiny_any else ''}"
