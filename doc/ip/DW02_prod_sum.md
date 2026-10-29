# DW02_prod_sum — sum of products

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW02_prod_sum.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | [CW_prod_sum](CW_prod_sum.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_prod_sum_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
`SUM` = Σ A_i · B_i over num_inputs pairs, where A_i = `A[i*A_width +: A_width]` and
B_i = `B[i*B_width +: B_width]`. TC = 1 treats every word as two's complement. Each
product is sign- (TC = 1) or zero-extended and the total is taken mod 2^SUM_width.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 5 | width of each A word |
| `B_width` | 5 | width of each B word |
| `num_inputs` | 3 | number of products |
| `SUM_width` | 12 | result width |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `num_inputs*A_width` | packed A words, word 0 in the low bits |
| `B` | input | `num_inputs*B_width` | packed B words, word 0 in the low bits |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `SUM` | output | `SUM_width` | sum of products mod 2^SUM_width |

## Behaviour
- Each product sign- (TC = 1) or zero-extended, total mod 2^SUM_width (library-defined).
- No overflow indication; the result wraps.

## Implementation
- num_inputs `DW02_mult` instances, then an accumulation loop at max(SUM_width, A_width + B_width) bits (each product sign- or zero-extended to that width), low SUM_width bits taken.

## Verification
- Spec: `DW02_prod_sum_chk` in `tests/spec/dp_chk.v` (signed integer loop Σ x·y), SAT-proven except the widest configuration (`sim_only`, 4,000 random vectors).
- Netlist: SKY130 HD and Nangate45, formal equivalence; `SKIPPED/SIM_PASS` = formal skipped for `sim_only`, gate-level simulation only.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=5, B_width=5, num_inputs=3, SUM_width=12 | PROVEN | PASS / PASS | 494 / 3392.0 um^2 |
| A_width=4, B_width=6, num_inputs=2, SUM_width=8 | PROVEN | PASS / PASS | 223 / 1644.1 um^2 |
| A_width=8, B_width=8, num_inputs=4, SUM_width=18 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1894 / 13001.2 um^2 |

- Planted bug (`tests/controls.d/dp.yaml`, file `DW02_prod_sum.v`, A_width=5, B_width=5, num_inputs=3, SUM_width=12): "unsigned products sign-extended". Caught in the 2026-10-27 controls run.

## Example
```verilog
DW02_prod_sum #(.A_width(5), .B_width(5), .num_inputs(3), .SUM_width(12)) u0 (
  .A(a), .B(b), .TC(tc), .SUM(sum));
```
