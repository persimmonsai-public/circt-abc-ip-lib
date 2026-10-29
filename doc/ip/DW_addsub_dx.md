# DW_addsub_dx — duplex adder/subtractor with saturation and averaging

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_addsub_dx.v`, `rtl/dw/cip_addsub_lane.v` |
| ChipWare | [CW_addsub_dx](CW_addsub_dx.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_addsub_dx_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Adds or subtracts `a` and `b` either as one width-bit operation (simplex, `dplx = 0`) or as
two independent parts (duplex, `dplx = 1`): part 1 = bits [p1_width-1:0] with ci1 → co1,
part 2 = bits [width-1:p1_width] with ci2 → co2. Each part supports two's complement or
unsigned operands, optional saturation and optional averaging (halving).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 24 | total operand width |
| `p1_width` | 8 | width of part 1 (low bits) in duplex mode |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | operand a |
| `b` | input | `width` | operand b |
| `ci1` | input | 1 | carry/borrow in: simplex, and part 1 in duplex |
| `ci2` | input | 1 | carry/borrow in of part 2 (duplex) |
| `addsub` | input | 1 | 0 = add, 1 = subtract |
| `tc` | input | 1 | 1 = two's complement, 0 = unsigned |
| `sat` | input | 1 | 1 = saturate, 0 = wrap |
| `avg` | input | 1 | 1 = halve the result |
| `dplx` | input | 1 | 0 = simplex, 1 = duplex |
| `sum` | output | `width` | result ({part 2, part 1} in duplex) |
| `co1` | output | 1 | carry/borrow out of part 1 (0 in simplex) |
| `co2` | output | 1 | carry/borrow out of part 2, or of the full operation in simplex |

## Behaviour
- Simplex: one full-width operation with ci1; co2 = its carry/borrow, co1 = 0 (library-defined).
- Duplex: part 1 (low p1_width bits, ci1 → co1) and part 2 (ci2 → co2), independent (library-defined).
- addsub = 0: a + b + ci; addsub = 1: a − b − ci (ci is a borrow-in, as for DW01_addsub) (library-defined).
- avg = 1: the exact result is halved, rounding toward −∞ (library-defined).
- sat = 1: a result outside the part's range clamps to its max/min (unsigned: all ones / 0; two's complement: 01..1 / 10..0); sat = 0 wraps (library-defined).
- co is the raw unsigned carry (add) or borrow (subtract) of the part operation, unaffected by tc, sat and avg (library-defined).

## Implementation
- Three `cip_addsub_lane` instances (full width, part 1, part 2) and an output mux on `dplx`. Each lane computes the exact result in n + 2 bits, then averages and saturates.
- Correct but larger than a shared-carry-chain design (family page).

## Verification
- Spec: `DW_addsub_dx_chk` in `tests/spec/dp_chk.v` (per-lane integer model), SAT-proven over all inputs at every configuration.
- Netlist: SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, p1_width=4 | PROVEN | PASS / PASS | 155 / 1228.7 um^2 |
| width=12, p1_width=5 | PROVEN | PASS / PASS | 179 / 1524.0 um^2 |
| width=24, p1_width=8 | PROVEN | PASS / PASS | 539 / 3729.8 um^2 |

- Planted bug (`tests/controls.d/dp.yaml`, file `cip_addsub_lane.v`, width=8, p1_width=4): "average of a negative result loses its sign". Caught in the 2026-10-27 controls run.

## Example
```verilog
DW_addsub_dx #(.width(24), .p1_width(8)) u0 (
  .a(a), .b(b), .ci1(ci1), .ci2(ci2), .addsub(addsub), .tc(tc),
  .sat(sat), .avg(avg), .dplx(dplx), .sum(sum), .co1(co1), .co2(co2));
```
