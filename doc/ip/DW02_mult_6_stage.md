# DW02_mult_6_stage — 6-stage pipelined multiplier (combinational multiplier plus 5 output registers)

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW02_mult_6_stage.v`, `rtl/dw/DW02_mult.v`, `rtl/dw/cip_pipe_reg.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_mult_6_stage_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
`PRODUCT = A * B` (two's complement when TC = 1), registered 6 − 1 = 5 times on
the rising edge of CLK: the product of the operands applied before edge t appears after
edge t + 4. There is no reset and no enable (the interface has neither). The
parameterised ChipWare equivalent is the native CW_mult_n_stage.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 8 | width of A |
| `B_width` | 8 | width of B |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | multiplicand |
| `B` | input | `B_width` | multiplier |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `CLK` | input | 1 | clock, rising edge |
| `PRODUCT` | output | `A_width+B_width` | A·B, delayed by 5 clock(s) |

## Behaviour
- Latency: 5 registers on CLK, no reset (library-defined); register contents before 5 edges have passed are not specified (no reset).
- TC is sampled with the operands (it goes through the combinational multiplier before the registers).
- PRODUCT is the full A_width + B_width bit product.

## Implementation
- Combinational `DW02_mult` followed by `cip_pipe_reg` with depth 5, stall_mode = 0, rst_mode = 0 (no reset).
- circt-abc's default flow does not retime ([retiming](../retiming.md)), so the registers are not spread through the array: the critical path is that of DW02_mult.

## Verification
- Spec: `DW02_mult_6_stage_ref` in `tests/spec/dp_ref.v` (via `dp_mult_stages_ref`: delays TC, A and B by 5 cycles and multiplies at the output), random simulation of 20,000 cycles.
- Netlist `BOUNDED(8)/SIM_PASS`: induction does not close for this block (family page), so the evidence is an 8-cycle bounded proof from reset plus 20,000-cycle gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, B_width=8 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 486 / 4411.7 um^2 |
| A_width=7, B_width=5 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 256 / 2482.4 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `DW02_mult_6_stage.v`. The `cip_pipe_reg.v` control ("stall (en) ignored", run on DW_mult_pipe) mutates the helper this block uses, but only changes behaviour when stall_mode = 1; this block instantiates it with stall_mode = 0.

### Formal (phase 2)

- Properties: `tests/formal/dp/DW02_mult_6_stage_props.v` (port level, from the contract), harness `tests/formal/dp/DW02_mult_6_stage_fv.v`, settings `tests/formal/dp/DW02_mult_6_stage.formal.yaml`.
- What they check: PRODUCT = A·B, unsigned or two's complement by TC, exactly 5 clock edge(s) after the operands are applied: one arbitrary operand set, chosen by a free `pick`, is tracked to the output, which must equal the reference product there (any other latency shows a different operand set's product). No reset or enable exists to check.
- Configurations: the manifest one(s), {8, 8}, {7, 5} (A_width, B_width), at full width.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW02_mult_6_stage`): PROVEN (abc pdr, no helper invariants) and COVERED at both; 8x8 takes about 4 minutes on a loaded host (timeout 900 s).
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`): 3: one stage short, TC ignored, B not sign-extended in DW02_mult — all caught.

## Example
```verilog
DW02_mult_6_stage #(.A_width(8), .B_width(8)) u0 (.A(a), .B(b), .TC(tc), .CLK(clk), .PRODUCT(p));
```
