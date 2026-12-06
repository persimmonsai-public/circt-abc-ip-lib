# DW_prod_sum_pipe — stallable pipelined sum of products

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_prod_sum_pipe.v` plus `rtl/dw/DW02_prod_sum.v` (which uses `rtl/dw/DW02_mult.v`), `rtl/dw/cip_pipe_reg.v` |
| ChipWare | [CW_prod_sum_pipe](CW_prod_sum_pipe.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_prod_sum_pipe_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `sum` = Σ a_i · b_i over `num_inputs` word pairs, where word i is
`a[i*a_width +: a_width]` / `b[i*b_width +: b_width]`, two's complement when
`tc = 1`, taken mod 2^sum_width. The result is delivered num_stages − 1
enabled clock edges after the operands.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 2 | width of each `a` word |
| `b_width` | 2 | width of each `b` word |
| `num_inputs` | 2 | number of products summed |
| `sum_width` | 4 | width of `sum` |
| `num_stages` | 2 | latency + 1; num_stages − 1 output registers (1 = combinational) |
| `stall_mode` | 1 | 0 = advance every cycle, 1 = advance only when `en = 1` |
| `rst_mode` | 1 | 0 = no reset, 1 = asynchronous, 2 = synchronous |
| `op_iso_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `en` | input | 1 | load enable (stall when 0 and `stall_mode = 1`) |
| `tc` | input | 1 | 1 = two's complement words |
| `a` | input | `a_width*num_inputs` | concatenated `a` words |
| `b` | input | `b_width*num_inputs` | concatenated `b` words |
| `sum` | output | `sum_width` | Σ a_i · b_i mod 2^sum_width |

## Behaviour

- Latency and stall (library-defined): the result is valid num_stages − 1 enabled clock edges after the operands are applied. `stall_mode = 0`: the pipeline advances every cycle (`en` ignored); `stall_mode = 1`: all stages advance when `en = 1` and hold when `en = 0`. `num_stages = 1` is combinational.
- `rst_mode` (library-defined; the ChipWare table gives this encoding): 0 = no reset, 1 = asynchronous, 2 = synchronous, `rst_n` active low; reset clears the output pipeline to 0.
- `op_iso_mode`: accepted and ignored (operand isolation is a power optimisation; no functional effect).
- All `_pipe` blocks load on `en = 1` (the ChipWare tables variously describe `en` as active low or "0 = stall, 1 = load"; this library uses en = 1 = load).
- Extension (library-defined): each product is sign- (`tc = 1`) or zero-extended (`tc = 0`), and the total is taken mod 2^sum_width.

## Implementation

- Combinational `DW02_prod_sum` followed by num_stages − 1 output registers (`cip_pipe_reg`). circt-abc's default flow does not retime ([retiming](../retiming.md)).

## Verification

- Spec: `DW_prod_sum_pipe_ref` in `tests/spec/dp_ref.v` (delays the operands and computes at the output with Verilog operators), 20,000-cycle random simulation with `en` biased to 0.7. No spec hook.
- Netlist: formal equivalence; the `sim_only` 4-input 8x8 configuration is gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=4, b_width=4, num_inputs=3, sum_width=10, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 299 / 2153.3 um² |
| a_width=6, b_width=5, num_inputs=2, sum_width=8, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | SIM_PASS | PASS / PASS | 253 / 2174.6 um² |
| a_width=8, b_width=8, num_inputs=4, sum_width=18, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1917 / 13519.2 um² |

Planted bugs (`tests/controls.d/dp.yaml`) on files this block uses:

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW02_prod_sum.v` | unsigned products sign-extended | run on DW02_prod_sum A_width=5, B_width=5, num_inputs=3, SUM_width=12 | caught |
| `cip_pipe_reg.v` (shared helper) | stall (`en`) ignored (`ld = 1'b1`) | run on DW_mult_pipe a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_prod_sum_pipe_props.v` (port level, from the contract), harness `tests/formal/dp/DW_prod_sum_pipe_fv.v`, settings `tests/formal/dp/DW_prod_sum_pipe.formal.yaml`.
- What they check: exact latency (one arbitrary operand set, chosen by a free `pick` at an advancing edge, is at the output after exactly num_stages − 1 advancing edges and equals the sum of the products a_i·b_i, each unsigned or two's complement by `tc`, mod 2^sum_width); stall_mode 0 advances every cycle whatever `en`, stall_mode 1 advances only on `en = 1` and the output holds on `en = 0`; rst_mode 0 ignores `rst_n` (a tracked set survives it), 1 forces the output to 0 while `rst_n` is low (asynchronous, which the simulation testbench cannot see), 2 leaves the output alone until the edge; after a reset the output stays 0 until the first post-reset operands arrive (every stage cleared); num_stages = 1 is checked combinationally; op_iso_mode has no effect (the same properties at 0 and 1).
- Configurations: {4, 4, 3, 10, 2, 1, 1, 0}, {6, 5, 2, 8, 3, 0, 2, 0} (manifest), {3, 3, 4, 8, 2, 1, 0, 0}, {3, 4, 2, 6, 1, 0, 1, 1} (a_width, b_width, num_inputs, sum_width, num_stages, stall_mode, rst_mode, op_iso_mode). The manifest's 8x8, 4-input configuration (`sim_only` there) did not prove within 600 s (four 8x8 product equivalences), so it is replaced by the narrow 3x3, 4-input one of the same class (BMC of the 8x8 one did not get past step 2 in 30 min with yices, bitwuzla or abc bmc3, so it stays with simulation); num_stages = 1 is added.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_prod_sum_pipe`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`): 5: synchronous reset ignored, stall ignored, one stage too many, `tc` ignored, unsigned products sign-extended in DW02_prod_sum — all caught.

## Example

```verilog
DW_prod_sum_pipe #(.a_width(4), .b_width(4), .num_inputs(3), .sum_width(10),
                   .num_stages(2), .stall_mode(1), .rst_mode(1), .op_iso_mode(0))
  u0 (.clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .sum(sum));
```
