"""Spec hooks for the coding family (doc/families/code.md).

Each hook is function(ip, params, out_dir) -> {"spec": PROVEN|SIM_PASS|FAIL,
"detail": ...}, named by `spec_hook: "code:<fn>"` in tests/manifest.d/code.yaml.

Independent Python references, written from public standards only:
  - CRC: a bit-serial model of this library's parameter semantics, and a
    separate byte-wise "catalogue" model (refin/refout/init/xorout, as in
    the Catalogue of parametrised CRC algorithms), cross-checked against the
    catalogue's published check values for "123456789".
  - 8b/10b: IEEE 802.3 clause 36 5b/6b and 3b/4b tables with the running
    disparity rules, self-checked (disparity, run length, comma, one-to-one)
    and turned into Verilog lookup tables that the RTL is compared with.
  - LFSR: primitivity of the RTL's own tap table (order of x in GF(2)[x]/p).

PROVEN is reported only when every input and state combination of the
checked function was covered (SAT, or exhaustive enumeration -- the detail
says which); otherwise SIM_PASS.
"""
from __future__ import annotations

import math
import random
import re
import subprocess
import sys
from pathlib import Path

FLOW = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(FLOW))

import tb  # noqa: E402
from job import sim_kw  # noqa: E402
from manifest import DW_DIR, entry, is_sim_only, rtl_files, spec_files  # noqa: E402
from run_ip import YOSYS  # noqa: E402


# ------------------------------------------------------------------ common
def _sat(chk: str, files, params: dict, out: Path):
    """'PROVEN', 'FAIL: ...' or None (solver timeout)."""
    g = " ".join(f"-G {k}={v}" for k, v in params.items())
    script = (f"read_slang -D SYNTHESIS --top {chk} {g} {' '.join(map(str, files))}\n"
              f"hierarchy -top {chk}\nproc\nflatten\nopt_clean\n"
              f"sat -verify -prove ok 1 -timeout 300 {chk}\n")
    try:
        p = subprocess.run([str(YOSYS), "-p", script], capture_output=True, text=True, timeout=400)
    except subprocess.TimeoutExpired:
        return None
    (out / "spec_sat.log").write_text(script + p.stdout + p.stderr)
    if p.returncode == 0 and "SUCCESS" in p.stdout:
        return "PROVEN"
    if "TIMEOUT!" in p.stdout:
        return None
    return "FAIL: " + (p.stdout + p.stderr)[-1200:]


def _compare(ip: str, params: dict, out: Path, ref: str, extra=(), name="spec_tb"):
    """Random cycle-by-cycle comparison of the RTL with reference model `ref`."""
    m = entry(ip)
    pl = tb.ports(ip, rtl_files(ip), params)
    text = tb.compare_tb(pl, ref, params, ip, params, **sim_kw(m))
    return tb.run(text, [*rtl_files(ip), *extra], out, name)


def _pstr(params: dict) -> str:
    return "#(" + ", ".join(f".{k}({v})" for k, v in params.items()) + ")" if params else ""


def _result(parts, proven: bool):
    """parts: [(ok, label, text)]."""
    bad = [f"{lab}: {txt[-800:]}" for ok, lab, txt in parts if not ok]
    if bad:
        return {"spec": "FAIL", "detail": "\n".join(bad)}
    return {"spec": "PROVEN" if proven else "SIM_PASS",
            "detail": "; ".join(lab for _, lab, _ in parts)}


# --------------------------------------------------------------------- CRC
CATALOGUE = [  # name, width, poly, init, refin/refout, xorout, check("123456789")
    ("CRC-8/SMBUS", 8, 0x07, 0x00, False, 0x00, 0xF4),
    ("CRC-16/IBM-3740", 16, 0x1021, 0xFFFF, False, 0x0000, 0x29B1),
    ("CRC-16/XMODEM", 16, 0x1021, 0x0000, False, 0x0000, 0x31C3),
    ("CRC-16/GENIBUS", 16, 0x1021, 0xFFFF, False, 0xFFFF, 0xD64E),
    ("CRC-16/KERMIT", 16, 0x1021, 0x0000, True, 0x0000, 0x2189),
    ("CRC-16/ARC", 16, 0x8005, 0x0000, True, 0x0000, 0xBB3D),
    ("CRC-32/ISO-HDLC", 32, 0x04C11DB7, 0xFFFFFFFF, True, 0xFFFFFFFF, 0xCBF43926),
    ("CRC-32/BZIP2", 32, 0x04C11DB7, 0xFFFFFFFF, False, 0xFFFFFFFF, 0xFC891918),
]
CHECK = b"123456789"


def _reflect(v: int, n: int) -> int:
    return int(format(v, f"0{n}b")[::-1], 2)


def crc_catalogue(width, poly, init, refl, xorout, data: bytes) -> int:
    """Byte-wise textbook CRC (Williams' "painless guide" model)."""
    mask, top = (1 << width) - 1, 1 << (width - 1)
    crc = init
    for byte in data:
        if refl:
            byte = _reflect(byte, 8)
        crc ^= byte << (width - 8)
        for _ in range(8):
            crc = ((crc << 1) ^ poly) & mask if crc & top else (crc << 1) & mask
    if refl:
        crc = _reflect(crc, width)
    return crc ^ xorout


class CrcModel:
    """This library's CRC semantics (rtl/dw/DW_crc_p.v header), bit-serial."""

    def __init__(self, p: dict):
        self.W, self.N = p.get("data_width", 16), p.get("poly_size", 16)
        cfg, self.bo = p.get("crc_cfg", 7), p.get("bit_order", 3)
        self.mask = (1 << self.N) - 1
        self.P = (p.get("poly_coef0", 4129) | p.get("poly_coef1", 0) << 16
                  | p.get("poly_coef2", 0) << 32 | p.get("poly_coef3", 0) << 48) & self.mask
        self.INIT = self.mask if cfg & 1 else 0
        self.XP = {0: 0, 1: self.mask, 2: 0x5555555555555555 & self.mask,
                   3: 0xAAAAAAAAAAAAAAAA & self.mask}[(cfg >> 1) & 3]
        self.REFL = self.bo in (1, 2)
        self.G = 8 if self.W % 8 == 0 else self.W
        self.D = -(-self.N // self.W)

    def perm(self, j):
        W, G = self.W, self.G
        return [W - 1 - j, j, W - (j // G + 1) * G + j % G, (j // G) * G + G - 1 - j % G][self.bo]

    def absorb(self, r, word):
        for j in range(self.W):
            fb = (r >> (self.N - 1) & 1) ^ (word >> self.perm(j) & 1)
            r = ((r << 1) & self.mask) ^ (self.P if fb else 0)
        return r

    def out(self, r):
        c = r ^ self.XP
        return _reflect(c, self.N) if self.REFL else c

    def unout(self, v):
        return (_reflect(v, self.N) if self.REFL else v) ^ self.XP

    def drain_words(self, r):
        sw = self.D * self.W
        s = (r ^ self.XP) << (sw - self.N)
        words = []
        for k in range(self.D):
            ch = s >> (sw - self.W * (k + 1)) & ((1 << self.W) - 1)
            words.append(sum((ch >> (self.W - 1 - j) & 1) << self.perm(j) for j in range(self.W)))
        return words

    def residual(self):
        r = 0
        for j in range(self.N):
            fb = (r >> (self.N - 1) & 1) ^ (self.XP >> (self.N - 1 - j) & 1)
            r = ((r << 1) & self.mask) ^ (self.P if fb else 0)
        return r

    def catalogue_entry(self):
        for e in CATALOGUE:
            _, w, poly, init, refl, xo, _ = e
            if (w, poly, init, refl, xo) == (self.N, self.P, self.INIT, self.REFL, self.XP):
                return e
        return None

    def pack(self, data: bytes) -> int:
        """Message bytes -> a data_width word, in the packing under which
        this bit_order matches the catalogue's byte-serial order."""
        if self.bo in (0, 2):                                   # first byte on top
            return int.from_bytes(data, "big")
        return int.from_bytes(data, "little")


def _crc_selfcheck(m: CrcModel):
    """The catalogue model reproduces every published check value, and this
    library's model agrees with it whenever the configuration is catalogued."""
    for name, w, poly, init, refl, xo, chk in CATALOGUE:
        got = crc_catalogue(w, poly, init, refl, xo, CHECK)
        assert got == chk, f"catalogue model {name}: {got:#x} != {chk:#x}"
    e = m.catalogue_entry()
    if e and m.W % 8 == 0 and 9 % (m.W // 8) == 0:
        words = [m.pack(CHECK[i:i + m.W // 8]) for i in range(0, 9, m.W // 8)]
        r = m.INIT
        for w in words:
            r = m.absorb(r, w)
        assert m.out(r) == e[6], f"{e[0]}: model {m.out(r):#x} != check {e[6]:#x}"
        return e, words
    return e, None


def crc_p(ip, params, out):
    m = CrcModel(params)
    entry_, chkwords = _crc_selfcheck(m)
    files = [*rtl_files(ip), *spec_files(ip)]
    parts, proven = [], False
    if not is_sim_only(ip, params):
        v = _sat(f"{ip}_chk", files, params, out)
        if v == "PROVEN":
            parts.append((True, "SAT proof against the bit-serial checker (all inputs)", ""))
            proven = True
        elif v is not None:
            parts.append((False, "SAT", v))
    if not proven:
        pl = tb.ports(f"{ip}_chk", files, params)
        ok, txt = tb.run(tb.check_ok_tb(pl, f"{ip}_chk", params, vectors=4000), files, out, "spec_tb")
        parts.append((ok, "4000 random vectors against the bit-serial checker", txt))
    # Python vectors: random words, plus the catalogue check string
    rnd = random.Random(1)
    vec = [(rnd.getrandbits(m.W), rnd.getrandbits(m.N)) for _ in range(500)]
    vec += [(0, 0), ((1 << m.W) - 1, 0)]
    if chkwords and len(chkwords) == 1:
        vec.append((chkwords[0], entry_[6]))
    lines = []
    for d, ci in vec:
        e = m.out(m.absorb(m.INIT, d))
        if rnd.random() < 0.3:
            ci = e
        lines.append(f"    data_in = {m.W}'h{d:x}; crc_in = {m.N}'h{ci:x}; #1;\n"
                     f"    if (crc_out !== {m.N}'h{e:x} || crc_ok !== 1'b{int(ci == e)}) begin\n"
                     f"      errors = errors + 1; if (errors < 5) $display(\"MISMATCH d=%h out=%h\", data_in, crc_out); end")
    text = (f"module tb;\n  reg [{m.W-1}:0] data_in; reg [{m.N-1}:0] crc_in; wire crc_ok; wire [{m.N-1}:0] crc_out;\n"
            f"  integer errors;\n  {ip} {_pstr(params)} dut(.data_in(data_in), .crc_in(crc_in), .crc_ok(crc_ok), .crc_out(crc_out));\n"
            "  initial begin\n    errors = 0;\n" + "\n".join(lines) +
            f"\n    if (errors == 0) $display(\"SIM PASS {len(vec)} vectors\"); else $display(\"SIM FAIL %0d\", errors);\n"
            "    $finish;\n  end\nendmodule\n")
    ok, txt = tb.run(text, rtl_files(ip), out, "py_tb")
    lab = f"{len(vec)} Python-model vectors"
    if chkwords and len(chkwords) == 1:
        lab += f" incl. {entry_[0]} check value {entry_[6]:#x} for \"123456789\""
    parts.append((ok, lab, txt))
    return _result(parts, proven)


def _script_tb(top, params, pl, steps, clock="clk"):
    """steps: [(inputs dict, expects dict)]; inputs set at the falling edge,
    outputs checked 1 ns after the next rising edge."""
    decl = "\n".join(f"  {'reg' if d == 'input' else 'wire'} [{w-1}:0] {n};" for n, d, w in pl)
    conns = ", ".join(f".{n}({n})" for n, _, _ in pl)
    body = []
    for i, (ins, exp) in enumerate(steps):
        body.append("    @(negedge clk); " + " ".join(f"{k} = {v};" for k, v in ins.items()))
        body.append("    @(posedge clk); #1;")
        for k, v in exp.items():
            body.append(f"    if ({k} !== {v}) begin errors = errors + 1; if (errors < 8) "
                        f"$display(\"MISMATCH step {i} {k}=%h want %h\", {k}, {v}); end")
    return (f"`timescale 1ns/1ps\nmodule tb;\n{decl}\n  integer errors;\n"
            f"  {top} {_pstr(params)} dut({conns});\n"
            f"  initial {clock} = 0;\n  always #5 {clock} = ~{clock};\n"
            "  initial begin\n    errors = 0;\n" + "\n".join(body) +
            f"\n    if (errors == 0) $display(\"SIM PASS {len(steps)} steps\"); else $display(\"SIM FAIL %0d\", errors);\n"
            "    $finish;\n  end\nendmodule\n")


def crc_s(ip, params, out):
    m = CrcModel(params)
    entry_, chkwords = _crc_selfcheck(m)
    ok, txt = _compare(ip, params, out, f"{ip}_ref", spec_files(ip))
    parts = [(ok, "20000-cycle random comparison with DW_crc_s_ref", txt)]
    rnd = random.Random(2)
    W, N = m.W, m.N
    hexw = lambda v: f"{W}'h{v:x}"   # noqa: E731
    hexn = lambda v: f"{N}'h{v:x}"   # noqa: E731
    idle = {"rst_n": "1'b1", "init_n": "1'b1", "enable": "1'b1", "drain": "1'b0",
            "ld_crc_n": "1'b1", "data_in": hexw(0), "crc_in": hexn(0)}
    res = m.residual()
    steps = [({**idle, "rst_n": "1'b0"}, {"crc_out": hexn(m.out(m.INIT)), "draining": "1'b0"})] * 2
    msgs = [chkwords] if chkwords else []
    msgs.append([rnd.getrandbits(W) for _ in range(7)])
    for msg in msgs:
        steps.append(({**idle, "init_n": "1'b0"}, {"crc_out": hexn(m.out(m.INIT)), "drain_done": "1'b0"}))
        r = m.INIT
        for w in msg:
            r = m.absorb(r, w)
            steps.append(({**idle, "data_in": hexw(w)},
                          {"crc_out": hexn(m.out(r)), "crc_ok": f"1'b{int(r == res)}", "draining": "1'b0"}))
        if msg is chkwords:
            assert m.out(r) == entry_[6]
        dw = m.drain_words(r)
        # drain request, then the drain cycles (data_in must be ignored)
        steps.append(({**idle, "drain": "1'b1", "data_in": hexw(rnd.getrandbits(W))},
                      {"draining": "1'b1", "data_out": hexw(dw[0]), "crc_out": hexn(m.out(r))}))
        for k, w in enumerate(dw):
            r = m.absorb(r, w)
            last = k == len(dw) - 1
            exp = {"crc_out": hexn(m.out(r)), "draining": f"1'b{int(not last)}",
                   "drain_done": f"1'b{int(last)}"}
            if not last:
                exp["data_out"] = hexw(dw[k + 1])
            if last:
                exp["crc_ok"] = f"1'b{int(r == res)}"
                if N % W == 0:
                    assert r == res, "residual theory"
            steps.append(({**idle, "data_in": hexw(rnd.getrandbits(W))}, exp))
        # enable low freezes everything
        steps.append(({**idle, "enable": "1'b0", "data_in": hexw(rnd.getrandbits(W)), "drain": "1'b1"},
                      {"crc_out": hexn(m.out(r)), "drain_done": "1'b1", "draining": "1'b0"}))
    # load, then a record (message + its CRC words) checks good
    x = rnd.getrandbits(N)
    steps.append(({**idle, "ld_crc_n": "1'b0", "crc_in": hexn(x)}, {"crc_out": hexn(x), "drain_done": "1'b0"}))
    r = m.unout(x)
    for w in [rnd.getrandbits(W) for _ in range(3)]:
        r = m.absorb(r, w)
        steps.append(({**idle, "data_in": hexw(w)}, {"crc_out": hexn(m.out(r))}))
    for w in m.drain_words(r):
        r = m.absorb(r, w)
        steps.append(({**idle, "data_in": hexw(w)}, {"crc_out": hexn(m.out(r)), "crc_ok": f"1'b{int(r == res)}"}))
    pl = tb.ports(ip, rtl_files(ip), params)
    ok, txt = tb.run(_script_tb(ip, params, pl, steps), rtl_files(ip), out, "py_tb")
    lab = f"{len(steps)}-step Python-model sequence (absorb, drain, load, record check)"
    if chkwords:
        lab += f" incl. {entry_[0]} check value {entry_[6]:#x} for \"123456789\""
    parts.append((ok, lab, txt))
    return _result(parts, False)


# -------------------------------------------------------------------- LFSR
def _factor(n):
    fs, p = set(), 2
    while p * p <= n and p < 100000:
        while n % p == 0:
            fs.add(p)
            n //= p
        p += 1
    if n == 1:
        return fs
    # Pollard rho for what is left (2**50-1's factors are small anyway)
    def isprime(x):
        if x < 2:
            return False
        for a in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
            if x % a == 0:
                return x == a
        d, s = x - 1, 0
        while d % 2 == 0:
            d, s = d // 2, s + 1
        for a in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
            y = pow(a, d, x)
            if y in (1, x - 1):
                continue
            for _ in range(s - 1):
                y = y * y % x
                if y == x - 1:
                    break
            else:
                return False
        return True

    def rec(x):
        if x == 1:
            return
        if isprime(x):
            fs.add(x)
            return
        c = 1
        while True:
            f = lambda v: (v * v + c) % x   # noqa: E731
            a = b = 2
            d = 1
            while d == 1:
                a, b = f(a), f(f(b))
                d = math.gcd(abs(a - b), x)
            if d != x:
                rec(d)
                rec(x // d)
                return
            c += 1
    rec(n)
    return fs


def _gf2_powmod(e, p, n):
    def mul(a, b):
        r = 0
        while b:
            if b & 1:
                r ^= a
            b >>= 1
            a <<= 1
            if a >> n & 1:
                a ^= p
        return r
    r, b = 1, 2
    while e:
        if e & 1:
            r = mul(r, b)
        b = mul(b, b)
        e >>= 1
    return r


def lfsr_taps_rtl():
    text = (DW_DIR / "cip_lfsr_next.v").read_text()
    return {int(n): int(h, 16) for n, h in re.findall(r"\(width ==\s*(\d+)\)\s*\?\s*50'h([0-9a-fA-F]+)", text)}


def lfsr_primitive(n, mask) -> bool:
    """Fibonacci taps (bit t-1 = tap t): s[k+n] = xor s[k+n-t];
    characteristic polynomial x^n + sum x^(n-t); primitive <=> period 2^n-1."""
    if n == 1:
        return mask == 1
    p = 1 << n
    for t in range(1, n + 1):
        if mask >> (t - 1) & 1:
            p |= 1 << (n - t)
    o = (1 << n) - 1
    return _gf2_powmod(o, p, n) == 1 and all(_gf2_powmod(o // q, p, n) != 1 for q in _factor(o))


def lfsr(ip, params, out):
    w = params.get("width", 8)
    ok, txt = _compare(ip, params, out, f"{ip}_ref", spec_files(ip))
    parts = [(ok, "20000-cycle random comparison with the tap-list reference model", txt)]
    taps = lfsr_taps_rtl()
    bad = [n for n in range(1, 51) if not lfsr_primitive(n, taps.get(n, 0))]
    parts.append((not bad, "every RTL tap mask (width 1..50) primitive in GF(2)",
                  f"non-primitive taps for widths {bad}"))
    if w <= 16:
        # free-running from reset: visits 2**w - 1 distinct states (all but
        # all-ones), then returns to 0
        period = (1 << w) - 1 if w > 1 else 2
        text = f"""`timescale 1ns/1ps
module tb;
  reg [{w-1}:0] data; reg load, cen, clk, reset; wire [{w-1}:0] count;
  reg seen [0:{(1 << w) - 1}];
  integer i, errors;
  DW03_lfsr_load #(.width({w})) dut(.data(data), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count));
  initial clk = 0;
  always #5 clk = ~clk;
  initial begin
    errors = 0; data = 0; load = 1; cen = 1; reset = 0;
    for (i = 0; i < {1 << w}; i = i + 1) seen[i] = 0;
    #12 reset = 1;
    for (i = 0; i < {period}; i = i + 1) begin
      if (seen[count]) begin errors = errors + 1; $display("REPEAT %h at %0d", count, i); end
      seen[count] = 1;
      @(posedge clk); #1;
    end
    if (count !== 0) begin errors = errors + 1; $display("NOT BACK AT 0: %h", count); end
    if (errors == 0) $display("SIM PASS period {period}"); else $display("SIM FAIL");
    $finish;
  end
endmodule
"""
        ok, txt = tb.run(text, rtl_files("DW03_lfsr_load"), out, "period_tb")
        parts.append((ok, f"maximal period {period} from reset (simulated)", txt))
    return _result(parts, False)


# ------------------------------------------------------------------ 8b/10b
S6 = ["100111", "011101", "101101", "110001", "110101", "101001", "011001", "111000",
      "111001", "100101", "010101", "110100", "001101", "101100", "011100", "010111",
      "011011", "100011", "010011", "110010", "001011", "101010", "011010", "111010",
      "110011", "100110", "010110", "110110", "001110", "101110", "011110", "101011"]
S4 = ["1011", "1001", "0101", "1100", "1101", "1010", "0110", "1110"]
K28_4 = ["0100", "1001", "0101", "0011", "0010", "1010", "0110", "1000"]  # after 001111
KSET = {(28, y) for y in range(8)} | {(x, 7) for x in (23, 27, 29, 30)}


def _inv(s):
    return s.translate(str.maketrans("01", "10"))


def _disp(s):
    return s.count("1") - s.count("0")


def _sub(s, rd):
    """RD+ uses the complement of unbalanced sub-blocks and of 111000/1100."""
    return _inv(s) if rd and (_disp(s) != 0 or s in ("111000", "1100")) else s


def rd_rule(s, rd):
    """IEEE 802.3 36.2.4.4: running disparity at the end of a sub-block."""
    if _disp(s) > 0 or s in ("000111", "0011"):
        return 1
    if _disp(s) < 0 or s in ("111000", "1100"):
        return 0
    return rd


def enc8b10b(byte, k, rd, k5=0):
    """-> (code-group string abcdeifghj, rd after). Library choices: k with a
    non-special byte encodes the data character; k5 forces K28.5."""
    if k5 and k:
        byte = 0xBC
    x, y = byte & 31, byte >> 5
    if k and (x, y) in KSET:
        cg = ("001111" + K28_4[y]) if x == 28 else (S6[x] + "1000")
        if rd:
            cg = _inv(cg)
    else:
        g6 = _sub(S6[x], rd)
        r1 = rd_rule(g6, rd)
        alt = y == 7 and ((r1 == 0 and x in (17, 18, 20)) or (r1 == 1 and x in (11, 13, 14)))
        cg = g6 + _sub("0111" if alt else S4[y], r1)
    return cg, rd_rule(cg[6:], rd_rule(cg[:6], rd))


def table8b10b(k5=0):
    """{(cg int, rd): (byte, k)} over the valid characters; self-checked."""
    t = {}
    chars = [(b, 0) for b in range(256)] + [((y << 5) | x, 1) for x, y in sorted(KSET)
                                           if not k5 or (x, y) == (28, 5)]
    for rd in (0, 1):
        for b, k in chars:
            cg, r2 = enc8b10b(b, k, rd)
            d = _disp(cg)
            assert d in (-2, 0, 2) and (r2 == rd) == (d == 0) and (d == 0 or (d > 0) == (rd == 0)), (b, k, rd, cg)
            assert "000000" not in cg and "111111" not in cg
            assert ("0011111" in cg or "1100000" in cg) == (k == 1 and b in (0x3C, 0xBC, 0xFC))
            key = (int(cg, 2), rd)
            assert key not in t, ("not one-to-one", b, k, rd)
            t[key] = (b, k)
    for (cg, rd), v in t.items():         # a code-group valid in both RDs means the same
        if (cg, 1 - rd) in t:
            assert t[(cg, 1 - rd)] == v
    # run length <= 5 across any two consecutive valid code-groups
    groups = {rd: [format(cg, "010b") for (cg, r) in t if r == rd] for rd in (0, 1)}
    for (cg, rd), (b, k) in t.items():
        s = format(cg, "010b")
        nxt = enc8b10b(b, k, rd)[1]
        for g in groups[nxt]:
            assert "000000" not in s + g and "111111" not in s + g
    return t


def _enc_table_v(name):
    """Initial-block assignments of memory `name`, indexed {k5, rd, k, byte}."""
    lines = []
    for k5 in (0, 1):
        for rd in (0, 1):
            for k in (0, 1):
                for b in range(256):
                    cg, r2 = enc8b10b(b, k, rd, k5)
                    lines.append(f"    {name}[{(k5 << 10) | (rd << 9) | (k << 8) | b}] = 11'b{cg}{r2};")
    return "\n".join(lines)


def _dec_table_v(name):
    """Initial-block assignments of memory `name`, indexed {k5, rd, cg}:
    {byte, k, code error, RD error, rd after}."""
    lines = []
    for k5 in (0, 1):
        t = table8b10b(k5)
        for rd in (0, 1):
            for cg in range(1024):
                s = format(cg, "010b")
                r2 = rd_rule(s[6:], rd_rule(s[:6], rd))
                if (cg, rd) in t:
                    (b, k), ce, re_ = t[(cg, rd)], 0, 0
                elif (cg, 1 - rd) in t:
                    (b, k), ce, re_ = t[(cg, 1 - rd)], 0, 1
                else:
                    b, k, ce, re_ = 0, 0, 1, 0
                lines.append(f"    {name}[{(k5 << 11) | (rd << 10) | cg}] = {{8'h{b:02x}, 1'b{k}, 1'b{ce}, 1'b{re_}, 1'b{r2}}};")
    return "\n".join(lines)


_REGS = """  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else if (en) step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else if (en) step;
  end endgenerate"""


def _enc_ref_v():
    return f"""// GENERATED by flow/hooks/code_fam.py from the Python 802.3 tables.
module DW_8b10b_enc_ref #(parameter bytes = 2, parameter k28_5_only = 0, parameter en_mode = 1,
                          parameter init_mode = 1, parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, init_rd_n, init_rd_val, input [bytes-1:0] k_char, input [bytes*8-1:0] data_in,
  output rd, output [bytes*10-1:0] data_out, input enable);
  reg [10:0] tbl [0:2047];
  initial begin
{_enc_table_v("tbl")}
  end
  reg rq; reg [bytes*10-1:0] dq, e; reg r; reg [10:0] t; integer l;
  wire en = (en_mode == 0) || enable;
  always @* begin
    r = (!init_rd_n && init_mode) ? init_rd_val : rq;
    for (l = 0; l < bytes; l = l + 1) begin
      t = tbl[{{k28_5_only != 0, r, k_char[bytes-1-l], data_in[(bytes-l)*8-1 -: 8]}}];
      e[(bytes-l)*10-1 -: 10] = t[10:1]; r = t[0];
    end
  end
  task clear; begin rq <= 0; dq <= 0; end endtask
  task step; begin
    if (!init_rd_n && !init_mode) rq <= init_rd_val;
    else begin rq <= r; dq <= e; end
  end endtask
{_REGS}
  assign rd = rq; assign data_out = dq;
endmodule
"""


def _dec_ref_v():
    return f"""// GENERATED by flow/hooks/code_fam.py from the Python 802.3 tables.
module DW_8b10b_dec_ref #(parameter bytes = 2, parameter k28_5_only = 0, parameter en_mode = 0,
                          parameter init_mode = 1, parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, init_rd_n, init_rd_val, input [bytes*10-1:0] data_in,
  output error, rd, output [bytes-1:0] k_char, output [bytes*8-1:0] data_out,
  output rd_err, code_err, input enable, output [bytes-1:0] rd_err_bus, code_err_bus);
  reg [11:0] tbl [0:4095];
  initial begin
{_dec_table_v("tbl")}
  end
  reg rq; reg [bytes*8-1:0] dq, d; reg [bytes-1:0] kq, req_, ceq, kd, red, ced;
  reg r; reg [11:0] t; integer l;
  wire en = (en_mode == 0) || enable;
  always @* begin
    r = (!init_rd_n && init_mode) ? init_rd_val : rq;
    for (l = 0; l < bytes; l = l + 1) begin
      t = tbl[{{k28_5_only != 0, r, data_in[(bytes-l)*10-1 -: 10]}}];
      d[(bytes-l)*8-1 -: 8] = t[11:4]; kd[bytes-1-l] = t[3]; ced[bytes-1-l] = t[2];
      red[bytes-1-l] = t[1]; r = t[0];
    end
  end
  task clear; begin rq <= 0; dq <= 0; kq <= 0; req_ <= 0; ceq <= 0; end endtask
  task step; begin
    if (!init_rd_n && !init_mode) rq <= init_rd_val;
    else begin rq <= r; dq <= d; kq <= kd; req_ <= red; ceq <= ced; end
  end endtask
{_REGS}
  assign rd = rq; assign data_out = dq; assign k_char = kq;
  assign rd_err_bus = req_; assign code_err_bus = ceq;
  assign rd_err = |req_; assign code_err = |ceq; assign error = |req_ | |ceq;
endmodule
"""


def _exhaustive_tb(ip, params, pl, lane_bits, lanes, set_rd, lane_field):
    """Every running disparity x every input combination on all lanes:
    cycle A sets the disparity register (init_rd_n with a balanced,
    RD-neutral character), cycle B applies the combination with init_rd_n
    high; DUT and reference are compared after both edges."""
    decl = "\n".join(f"  reg [{w-1}:0] {n};" if d == "input" else f"  wire [{w-1}:0] {n}_t, {n}_g;"
                     for n, d, w in pl)
    outs = [n for n, d, _ in pl if d == "output"]
    cmp_ = " || ".join(f"({n}_t !== {n}_g)" for n in outs)
    conn = lambda s: ", ".join(f".{n}({n}{s if d == 'output' else ''})" for n, d, _ in pl)  # noqa: E731
    total = 2 * (1 << (lane_bits * lanes))
    return f"""`timescale 1ns/1ps
module tb;
{decl}
  integer errors; reg [31:0] combo; integer rd0;
  {ip} {_pstr(params)} dut({conn("_t")});
  {ip}_ref {_pstr(params)} ref_({conn("_g")});
  initial clk = 0;
  always #5 clk = ~clk;
  task check; begin
    if ({cmp_}) begin errors = errors + 1;
      if (errors < 8) $display("MISMATCH combo=%h rd0=%0d", combo, rd0); end
  end endtask
  initial begin
    errors = 0; enable = 1; init_rd_n = 1; init_rd_val = 0; rst_n = 0;
    {set_rd}
    @(negedge clk); rst_n = 1;
    for (rd0 = 0; rd0 < 2; rd0 = rd0 + 1)
      for (combo = 0; combo < {1 << (lane_bits * lanes)}; combo = combo + 1) begin
        @(negedge clk); init_rd_n = 0; init_rd_val = rd0; {set_rd}
        @(posedge clk); #1; check;
        @(negedge clk); init_rd_n = 1; {lane_field}
        @(posedge clk); #1; check;
      end
    if (errors == 0) $display("SIM PASS {total} combinations"); else $display("SIM FAIL %0d", errors);
    $finish;
  end
endmodule
"""


def _tables_ok(k5):
    try:
        table8b10b(k5)
        return True, ""
    except AssertionError as e:
        return False, f"Python 802.3 table self-check failed: {e!r}"


def enc8b10b_hook(ip, params, out):
    bytes_, k5 = params.get("bytes", 2), params.get("k28_5_only", 0)
    ok, txt = _tables_ok(k5)
    parts = [(ok, "802.3 tables self-checked (disparity, run length <= 5, comma only in K28.1/5/7, one-to-one)", txt)]
    ref = out / "enc_ref.v"
    ref.write_text(_enc_ref_v())
    ok, txt = _compare(ip, params, out, f"{ip}_ref", [ref])
    parts.append((ok, "20000-cycle random comparison with the table reference", txt))
    proven = False
    if bytes_ <= 2:
        pl = tb.ports(ip, rtl_files(ip), params)
        bal = "data_in = {%d{8'hB5}}; k_char = 0;" % bytes_          # D.21.5, RD-neutral
        field = "{k_char, data_in} = combo;" if bytes_ == 1 else \
                "k_char = {combo[17], combo[8]}; data_in = {combo[16:9], combo[7:0]};"
        text = _exhaustive_tb(ip, params, pl, 9, bytes_, bal, field)
        ok, txt = tb.run(text, [*rtl_files(ip), ref], out, "exh_tb", timeout=1500)
        parts.append((ok, f"exhaustive: both disparities x all {1 << 9 * bytes_} (k_char, data_in) "
                          "combinations, every lane, against the table", txt))
        proven = ok
    # round trip through the decoder
    dec_p = {"bytes": bytes_, "k28_5_only": k5, "en_mode": 0, "init_mode": 1,
             "rst_mode": params.get("rst_mode", 0), "op_iso_mode": 0}
    ks = [0xBC] if k5 else sorted((y << 5) | x for x, y in KSET)
    kl = ", ".join(f"8'h{b:02x}" for b in ks)
    text = f"""`timescale 1ns/1ps
module tb;
  reg clk, rst_n; reg [{bytes_-1}:0] k; reg [{8*bytes_-1}:0] d;
  wire rd_e, rd_d, err, rerr, cerr; wire [{10*bytes_-1}:0] cg; wire [{bytes_-1}:0] kd, reb, ceb;
  wire [{8*bytes_-1}:0] dd;
  reg [{bytes_-1}:0] k1; reg [{8*bytes_-1}:0] d1; reg rde1;
  reg [7:0] kt [0:{len(ks)-1}];
  integer cyc, l, errors;
  {ip} {_pstr(params)} enc(.clk(clk), .rst_n(rst_n), .init_rd_n(1'b1), .init_rd_val(1'b0),
      .k_char(k), .data_in(d), .rd(rd_e), .data_out(cg), .enable(1'b1));
  DW_8b10b_dec {_pstr(dec_p)} dec(.clk(clk), .rst_n(rst_n), .init_rd_n(1'b1), .init_rd_val(1'b0),
      .data_in(cg), .error(err), .rd(rd_d), .k_char(kd), .data_out(dd), .rd_err(rerr),
      .code_err(cerr), .enable(1'b1), .rd_err_bus(reb), .code_err_bus(ceb));
  initial clk = 0;
  always #5 clk = ~clk;
  initial begin
    {{{", ".join(f"kt[{i}]" for i in range(len(ks)))}}} = {{{kl}}};
    errors = 0; rst_n = 0; k = 0; d = 0;
    @(negedge clk); @(negedge clk); rst_n = 1;
    for (cyc = 0; cyc < 20000; cyc = cyc + 1) begin
      @(negedge clk);
      for (l = 0; l < {bytes_}; l = l + 1) begin
        k[l] = ($urandom % 6) == 0;
        d[8*l +: 8] = k[l] ? kt[$urandom % {len(ks)}] : $urandom;
      end
      @(posedge clk); #1;
      // dec registers enc's registered output: one cycle behind the input
      if (cyc >= 3 && (dd !== d1 || kd !== k1 || err !== 1'b0 || rd_d !== rde1)) begin
        errors = errors + 1;
        if (errors < 8) $display("ROUND TRIP cyc=%0d sent=%h/%b got=%h/%b err=%b", cyc, d1, k1, dd, kd, err);
      end
      d1 = d; k1 = k; rde1 = rd_e;
    end
    if (errors == 0) $display("SIM PASS round trip"); else $display("SIM FAIL %0d", errors);
    $finish;
  end
endmodule
"""
    ok, txt = tb.run(text, list(dict.fromkeys([*rtl_files(ip), *rtl_files("DW_8b10b_dec")])), out, "rt_tb")
    parts.append((ok, "20000-cycle enc->dec round trip of random valid characters (no errors, data and RD tracked)", txt))
    return _result(parts, proven)


def dec8b10b_hook(ip, params, out):
    bytes_, k5 = params.get("bytes", 2), params.get("k28_5_only", 0)
    ok, txt = _tables_ok(k5)
    parts = [(ok, "802.3 tables self-checked", txt)]
    ref = out / "dec_ref.v"
    ref.write_text(_dec_ref_v())
    ok, txt = _compare(ip, params, out, f"{ip}_ref", [ref])
    parts.append((ok, "20000-cycle random comparison with the table reference", txt))
    proven = False
    if bytes_ <= 2:
        pl = tb.ports(ip, rtl_files(ip), params)
        bal = "data_in = {%d{10'b1010101010}};" % bytes_            # D.21.5, RD-neutral
        field = "data_in = combo;"
        text = _exhaustive_tb(ip, params, pl, 10, bytes_, bal, field)
        ok, txt = tb.run(text, [*rtl_files(ip), ref], out, "exh_tb", timeout=3000)
        parts.append((ok, f"exhaustive: both disparities x all {1 << 10 * bytes_} data_in values against "
                          "the table (decode, k_char, code/RD errors, RD)", txt))
        proven = ok
    return _result(parts, proven)


def unbal8b10b_hook(ip, params, out):
    k5 = params.get("k28_5_only", 0)
    ok, txt = _tables_ok(k5)
    parts = [(ok, "802.3 tables self-checked", txt)]
    lines = []
    for k in (0, 1):
        for b in range(256):
            e = int(_disp(enc8b10b(b, k, 0, k5)[0]) != 0)
            lines.append(f"    k_char = {k}; data_in = 8'h{b:02x}; #1; if (unbal !== 1'b{e}) begin "
                         f"errors = errors + 1; $display(\"MISMATCH k=%b d=%h\", k_char, data_in); end")
    text = (f"module tb;\n  reg k_char; reg [7:0] data_in; wire unbal; integer errors;\n"
            f"  {ip} {_pstr(params)} dut(.k_char(k_char), .data_in(data_in), .unbal(unbal));\n"
            "  initial begin\n    errors = 0;\n" + "\n".join(lines) +
            "\n    if (errors == 0) $display(\"SIM PASS 512\"); else $display(\"SIM FAIL\");\n"
            "    $finish;\n  end\nendmodule\n")
    ok, txt = tb.run(text, rtl_files(ip), out, "exh_tb")
    parts.append((ok, "exhaustive: all 512 (k_char, data_in) inputs against the Python 802.3 encoder", txt))
    return _result(parts, ok)
