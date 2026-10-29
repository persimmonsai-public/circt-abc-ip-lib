# DW_cmp_dx — duplex comparator

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_cmp_dx.v` (self-contained, no helpers) |
| ChipWare | [CW_cmp_dx](CW_cmp_dx.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_cmp_dx_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Compares `a` with `b` either as one full-width word (simplex, `dplx = 0`) or
as two independent parts (duplex, `dplx = 1`): part 1 is the low `p1_width`
bits, part 2 the remaining high bits. Each part produces less-than, equal and
greater-than flags; comparisons are two's complement when `tc = 1`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 24 | operand width |
| `p1_width` | 16 | width of part 1 (low bits) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | operand a |
| `b` | input | `width` | operand b |
| `tc` | input | 1 | 1 = two's complement |
| `dplx` | input | 1 | 1 = duplex (two parts), 0 = simplex |
| `lt1` | output | 1 | part 1: a < b |
| `eq1` | output | 1 | part 1: a == b |
| `gt1` | output | 1 | part 1: a > b |
| `lt2` | output | 1 | part 2 (duplex) or full width (simplex): a < b |
| `eq2` | output | 1 | part 2 or full width: a == b |
| `gt2` | output | 1 | part 2 or full width: a > b |

## Behaviour

- `dplx = 1`: `lt1/eq1/gt1` compare `a[p1_width-1:0]` with `b[p1_width-1:0]`; `lt2/eq2/gt2` compare `a[width-1:p1_width]` with `b[width-1:p1_width]`; both two's complement when `tc = 1`.
- `dplx = 0`: `lt2/eq2/gt2` compare the full width (two's complement when `tc = 1`).
- Simplex part 1 (library-defined): `lt1/eq1/gt1` always compare the low `p1_width` bits, and are signed only when `tc = 1` and `dplx = 1` (in simplex mode they compare unsigned).

## Implementation

- Part 1 is a (p1_width+1)-bit signed compare with the sign bit gated by `tc & dplx`.
- Part 2 compares the full words with the low part masked to zero in duplex mode, which leaves the order of the high parts and the same sign bit.

## Verification

- Spec: `DW_cmp_dx_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, p1_width=4 | PROVEN | PASS / PASS | 33 / 195.2 um² |
| width=12, p1_width=5 | PROVEN | PASS / PASS | 51 / 307.8 um² |
| width=24, p1_width=16 | PROVEN | PASS / PASS | 81 / 478.0 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_cmp_dx.v` | part 1 signed in simplex mode (`s1 = tc`) | width=8, p1_width=4 | caught |

## Example

```verilog
DW_cmp_dx #(.width(24), .p1_width(16))
  u0 (.a(a), .b(b), .tc(tc), .dplx(dplx),
      .lt1(lt1), .eq1(eq1), .gt1(gt1), .lt2(lt2), .eq2(eq2), .gt2(gt2));
```
