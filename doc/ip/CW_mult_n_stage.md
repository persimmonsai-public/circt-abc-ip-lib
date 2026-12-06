# CW_mult_n_stage — pipelined multiplier with a stage-count parameter

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_mult_n_stage.v`, `rtl/dw/DW02_mult.v`, `rtl/dw/cip_pipe_reg.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_mult_n_stage.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z = A * B` (two's complement when TC = 1), registered stages − 1 times on the rising edge
of CLK; stages = 1 is combinational. No reset. Like DW02_mult_<n>_stage with the stage count
as a parameter; native because there is no single DW module to wrap
(`DW02_mult_n_stage` has no template).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `wA` | 8 | width of A |
| `wB` | 8 | width of B |
| `stages` | 2 | pipeline stages; stages − 1 output registers |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `wA` | multiplicand |
| `B` | input | `wB` | multiplier |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `CLK` | input | 1 | clock, rising edge |
| `Z` | output | `wA+wB` | A·B, delayed by stages − 1 clocks |

## Behaviour
- Latency: stages − 1 registers on CLK, no reset (library-defined); stages = 1 is combinational.
- Z width: ChipWare's public table lists wA + wB − 1, which cannot hold the product; this library reads it as the range [wA+wB-1:0], i.e. wA + wB bits (the same width as PRODUCT of the fixed DW02_mult_2_stage … DW02_mult_6_stage; there is no DW02_mult_n_stage).
- Register contents before stages − 1 edges have passed are not specified (no reset).

## Implementation
- Combinational `DW02_mult` followed by `cip_pipe_reg` with depth stages − 1, stall_mode = 0, rst_mode = 0.
- circt-abc's default flow does not retime ([retiming](../retiming.md)), so the critical path is that of DW02_mult.

## Verification
- Spec: `CW_mult_n_stage_ref` in `tests/spec/dp_ref.v` (via `dp_mult_stages_ref`: delays the operands and multiplies at the output), random simulation of 20,000 cycles.
- Netlist: SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wB=8, stages=2 | SIM_PASS | PASS / PASS | 422 / 3130.5 um^2 |
| wA=6, wB=7, stages=4 | SIM_PASS | PASS / PASS | 278 / 2548.7 um^2 |
| wA=4, wB=4, stages=1 | SIM_PASS | PASS / PASS | 61 / 409.1 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `cw/CW_mult_n_stage.v`. The `cip_pipe_reg.v` control ("stall (en) ignored") does not change this block, which uses stall_mode = 0.

### Formal (phase 2)

- Properties: `tests/formal/dp/CW_mult_n_stage_props.v` (port level, from the contract), harness `tests/formal/dp/CW_mult_n_stage_fv.v`, settings `tests/formal/dp/CW_mult_n_stage.formal.yaml`.
- What they check: Z = A·B, unsigned or two's complement by TC, exactly stages − 1 clock edge(s) after the operands are applied: one arbitrary operand set, chosen by a free `pick`, is tracked to the output, which must equal the reference product there (any other latency shows a different operand set's product). stages = 1 is checked combinationally. There is no reset or enable to check.
- Configurations: the manifest ones, {8, 8, 2}, {6, 7, 4}, {4, 4, 1}, plus {5, 3, 6} (wA, wB, stages).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py CW_mult_n_stage`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`): 2: one stage too many, TC ignored — both caught.

## Example
```verilog
CW_mult_n_stage #(.wA(8), .wB(8), .stages(2)) u0 (.A(a), .B(b), .TC(tc), .CLK(clk), .Z(z));
```
