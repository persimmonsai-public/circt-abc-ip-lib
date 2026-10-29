# CW_div_sat — integer divider with saturated quotient

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_div_sat.v`, `rtl/dw/DW_div.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_div_sat.scala` (no DesignWare template) |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function
Divides `a` by `b` (two's complement when tc_mode = 1). The exact quotient, rounded toward
zero, is clamped to q_width bits; `saturation = 1` when it was clamped. The exact quotient
includes the case a fixed-width divider wraps, −2^(a_width−1) / −1. The remainder is as
DW_div. ChipWare-only interface with no DesignWare equivalent.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | dividend width |
| `b_width` | 8 | divisor and remainder width |
| `q_width` | 8 | quotient width |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement |
| `rem_mode` | 1 | 1 = remainder with a's sign, 0 = modulus with b's sign (as DW_div) |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | dividend |
| `b` | input | `b_width` | divisor |
| `quotient` | output | `q_width` | saturated quotient |
| `remainder` | output | `b_width` | remainder or modulus (as DW_div) |
| `divide_by_0` | output | 1 | 1 when b = 0 |
| `saturation` | output | 1 | 1 when the quotient was clamped |

## Behaviour
- Clamp range: [0, 2^q_width − 1] unsigned, [−2^(q_width−1), 2^(q_width−1) − 1] signed (library-defined).
- −2^(a_width−1) / −1 is computed exactly (DW_div wraps it) and then clamped (library-defined).
- remainder: as DW_div — rem_mode = 1 takes a's sign, rem_mode = 0 is the modulus with b's sign.
- b = 0: divide_by_0 = 1, saturation = 0, quotient = the q_width extreme in a's direction (unsigned: all ones; signed: largest positive, or most negative when a < 0), remainder = a's low bits (library-defined).

## Implementation
- `DW_div #(a_width, b_width, tc_mode, rem_mode)` for quotient, remainder and divide_by_0 (DW_div is a restoring array).
- The a_width-bit quotient is extended to W = max(a_width + 1, q_width) + 1 bits with a fix-up for the wrap case, compared against the q_width limits and clamped.

## Verification
- Spec: `CW_div_sat_chk` in `tests/spec/dp_chk.v` (64-bit integer model: Verilog `/` and `%`, then clamp); per the manifest, SAT is planned for every configuration except the widest (`sim_only`, random simulation). Not yet run.
- Not yet through `flow/regress.py` or `flow/controls.py` (family page, "Added since that run").

Manifest configurations (`tests/manifest.d/dp.yaml`), not yet regressed:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, q_width=8, tc_mode=0, rem_mode=1 | not yet regressed | not yet regressed | — |
| a_width=8, b_width=8, q_width=8, tc_mode=1, rem_mode=1 | not yet regressed | not yet regressed | — |
| a_width=8, b_width=4, q_width=5, tc_mode=1, rem_mode=0 | not yet regressed | not yet regressed | — |
| a_width=10, b_width=5, q_width=6, tc_mode=0, rem_mode=1 | not yet regressed | not yet regressed | — |
| a_width=6, b_width=6, q_width=9, tc_mode=1, rem_mode=1 | not yet regressed | not yet regressed | — |
| a_width=16, b_width=8, q_width=10, tc_mode=1, rem_mode=0 (`sim_only`) | not yet regressed | not yet regressed | — |

- Planted bug (`tests/controls.d/dp.yaml`, file `cw/CW_div_sat.v`, a_width=8, b_width=8, q_width=8, tc_mode=1, rem_mode=1): "most-negative / -1 wraps instead of saturating". Not yet run.
- Planted bug (`tests/controls.d/dp.yaml`, file `cw/CW_div_sat.v`, a_width=10, b_width=5, q_width=6, tc_mode=0, rem_mode=1): "saturation raised on divide by zero". Not yet run.

## Example
```verilog
CW_div_sat #(.a_width(8), .b_width(8), .q_width(8), .tc_mode(0), .rem_mode(1)) u0 (
  .a(a), .b(b), .quotient(q), .remainder(r), .divide_by_0(dz), .saturation(sat));
```
