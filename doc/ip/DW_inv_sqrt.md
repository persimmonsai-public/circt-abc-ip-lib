# DW_inv_sqrt — fixed-point reciprocal square root b = 1/sqrt(a) with range flag

[Index](README.md) · [Family: Fixed-point math](../families/fxp.md)

| | |
|---|---|
| Family | fxp |
| RTL | `rtl/dw/DW_inv_sqrt.v` (self-contained; no internal helpers) |
| ChipWare | none (chisel-chipware lists no fixed-point inverse square root) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_inv_sqrt_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Combinational fixed-point reciprocal square root. The input `a` is an
`a_width`-bit fraction x = a / 2^a_width, normalized to [1/4, 1) (one of
the two MSBs set). The output `b` is 1/sqrt(x) with one integer bit
(b / 2^(a_width−1)), truncated exactly; `t` flags inputs below the
normalized range. The formats, `t` and the contract are library-defined.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` and `b`; legal ≥ 2 (not checked by the RTL) |
| `prec_control` | 0 | from the chisel-interface binding (not in the `_inst.v` template), legal 0 to (a_width−2)/2; accepted and ignored (always full precision) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | x = a / 2^a_width; normalized range [1/4, 1) |
| `b` | output | `a_width` | 1/sqrt(x) as b / 2^(a_width−1), truncated |
| `t` | output | 1 | 1 when a is below the normalized range (a[a_width−1:a_width−2] = 0, including a = 0) |

## Behaviour

- n = a_width below.
- Output b (library-defined): exact truncation — the largest n-bit b with b² · a ≤ 2^(3n−2); equivalently b = min(floor(2^(n−1) / sqrt(x)), 2^n − 1).
- a = 0 gives all ones.
- Inside the normalized range b ≤ exact < b + 1 ulp, apart from x = 1/4, whose exact result 2.0 does not fit: b saturates to all ones there, as for every x below 1/4.
- 1/sqrt(x) is never exactly representable in this format (b²·a = 2^(3n−2) would need b = 2^n).
- Output t (library-defined): t = 1 when a[n−1:n−2] = 0; then 1/sqrt(x) > 2 and b is saturated.
- `prec_control`: accepted and ignored; the result always has full precision.

## Implementation

- Bit-serial, fully unrolled: for k = n−1..0, b[k] is set when (b + 2^k)²·a ≤ C = 2^(3n−2).
- The test is tracked exactly with the remainder R = C − b²·a and the running product P = b·a; the trial difference is P·2^(k+1) + a·2^(2k). Datapath width 3·a_width + 1.
- No approximation: the integer result is exact.

## Verification

- Spec check: hook `fxp:check` (`flow/hooks/fxp.py`): each configuration is simulated in Icarus and every output is checked against the exact reference `tests/fxp/fxpref.py` (`inv_sqrt`): b = min(isqrt(C // a), 2^n − 1) and t are pure integer arithmetic, compared bit for bit. Each spec job first self-checks the reference against its defining inequality b²a ≤ C < (b+1)²a.
- Coverage: exhaustive (every input, reported PROVEN) up to 20 bits (n = 2, 4, 8, 10, 12, 16, 20); at 32 bits 60,000 directed + random vectors (SIM_PASS). Netlists up to 12 bits are checked by SAT equivalence; 16, 20 and 32-bit configurations are `sim_only` (gate-level simulation, reported SKIPPED/SIM_PASS). a_width = 48 was also simulated by hand with 20,000 vectors (not in the manifest).

Numbers from the 2026-10-27 run (`results/summary.md`; `results/` is local and not committed):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=2, prec_control=0 | PROVEN | PASS / PASS | 3 / 7.5 um² |
| a_width=4, prec_control=1 | PROVEN | PASS / PASS | 9 / 41.3 um² |
| a_width=8, prec_control=0 | PROVEN | PASS / PASS | 508 / 3166.8 um² |
| a_width=10, prec_control=4 | PROVEN | PASS / PASS | 1378 / 9434.0 um² |
| a_width=12, prec_control=0 | PROVEN | PASS / PASS | 2117 / 14586.5 um² |
| a_width=16, prec_control=0 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 3999 / 28372.2 um² |
| a_width=20, prec_control=0 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 6656 / 47206.5 um² |
| a_width=32, prec_control=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 19846 / 139869.1 um² |

Planted bugs (`tests/controls.d/fxp.yaml`), file `DW_inv_sqrt.v`; the spec check must fail:

| config | change | what |
|---|---|---|
| a_width=8, prec_control=0 | `assign t = ~(a[W-1] \| a[W-2]);` → `assign t = ~a[W-1];` | t flags [1/4, 1/2) as out of range |
| a_width=12, prec_control=0 | `D = (P[j] << (K + 1)) + (A << (2 * K))` → `D = (P[j] << (K + 1))` | a·2^(2k) term missing from the trial square |
| a_width=32, prec_control=0 | `P[j] + (A << K)` → `P[j] + ((A >> 1) << (K + 1))` | running product b·a drops the LSB of a (32-bit, random vectors) |

## Example

```verilog
DW_inv_sqrt #(.a_width(8), .prec_control(0)) u0 (.a(a), .b(b), .t(t));
```
