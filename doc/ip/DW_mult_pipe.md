# DW_mult_pipe — stallable pipelined multiplier

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_mult_pipe.v` plus `rtl/dw/DW02_mult.v`, `rtl/dw/cip_pipe_reg.v` |
| ChipWare | [CW_mult_pipe](CW_mult_pipe.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_mult_pipe_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `product = a * b`, two's complement when `tc = 1` and unsigned
when `tc = 0`, delivered num_stages − 1 enabled clock edges after the
operands are applied. The pipeline can be stalled with `en` when
`stall_mode = 1`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 2 | width of `a` |
| `b_width` | 2 | width of `b` |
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
| `tc` | input | 1 | 1 = two's complement operands |
| `a` | input | `a_width` | multiplicand |
| `b` | input | `b_width` | multiplier |
| `product` | output | `a_width+b_width` | `a * b` |

## Behaviour

- Latency and stall (library-defined): the result is valid num_stages − 1 enabled clock edges after the operands are applied. `stall_mode = 0`: the pipeline advances every cycle (`en` ignored); `stall_mode = 1`: all stages advance when `en = 1` and hold when `en = 0`. `num_stages = 1` is combinational.
- `rst_mode` (library-defined; the ChipWare table gives this encoding): 0 = no reset, 1 = asynchronous, 2 = synchronous, `rst_n` active low; reset clears the output pipeline to 0.
- `op_iso_mode`: accepted and ignored (operand isolation is a power optimisation; no functional effect).
- All `_pipe` blocks load on `en = 1` (the ChipWare tables variously describe `en` as active low or "0 = stall, 1 = load"; this library uses en = 1 = load).
- The chisel-chipware table gives CW_mult_pipe's `product` as `a_width+b_width-1` bits, which cannot hold the product; this library uses `a_width+b_width` bits, as the DW template does.

## Implementation

- A combinational `DW02_mult` followed by num_stages − 1 output registers (`cip_pipe_reg`). circt-abc's default flow does not retime ([retiming](../retiming.md)), so the registers are not spread through the multiplier: the critical path is that of the combinational multiplier.

## Verification

- Spec: `DW_mult_pipe_ref` in `tests/spec/dp_ref.v` (delays the operands and computes at the output with Verilog operators), 20,000-cycle random simulation with `en` biased to 0.7. No spec hook.
- Netlist: formal equivalence where it closes; the 8x8/3-stage configuration hit the SAT timeout (300 s) and the `sim_only` 16x16 configuration is gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 434 / 3279.4 um² |
| a_width=6, b_width=10, num_stages=4, stall_mode=0, rst_mode=2, op_iso_mode=0 | SIM_PASS | PASS / PASS | 525 / 4468.0 um² |
| a_width=8, b_width=8, num_stages=3, stall_mode=1, rst_mode=0, op_iso_mode=1 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 449 / 3950.0 um² |
| a_width=4, b_width=4, num_stages=1, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 62 / 409.1 um² |
| a_width=16, b_width=16, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1862 / 13884.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `cip_pipe_reg.v` (shared helper) | stall (`en`) ignored (`ld = 1'b1`) | run on DW_mult_pipe a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_mult_pipe_props.v` (port level, from the contract), harness `tests/formal/dp/DW_mult_pipe_fv.v`, settings `tests/formal/dp/DW_mult_pipe.formal.yaml`.
- What they check: exact latency (one arbitrary operand set, chosen by a free `pick` at an advancing edge, is at the output after exactly num_stages − 1 advancing edges and equals `a * b`, unsigned or two's complement by `tc`, computed from the contract with Verilog operators); stall_mode 0 advances every cycle whatever `en`, stall_mode 1 advances only on `en = 1` and the output holds on `en = 0`; rst_mode 0 ignores `rst_n` (a tracked set survives it), 1 forces the output to 0 while `rst_n` is low (asynchronous, which the simulation testbench cannot see), 2 leaves the output alone until the edge; after a reset the output stays 0 until the first post-reset operands arrive (every stage cleared); num_stages = 1 is checked combinationally; op_iso_mode has no effect (the same properties at 0 and 1).
- Configurations: the manifest ones except the `sim_only` 16x16: {8, 8, 2, 1, 1, 0}, {6, 10, 4, 0, 2, 0}, {8, 8, 3, 1, 0, 1}, {4, 4, 1, 1, 1, 0} (a_width, b_width, num_stages, stall_mode, rst_mode, op_iso_mode). The data property is proven at full manifest width: an 8x8 configuration takes about 100 s.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_mult_pipe`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`, `tests/controls.d/dp.yaml`): 6: stall ignored (`dp.yaml`), asynchronous reset made synchronous, rst_mode 0 given a reset, output taken from the first register, one stage too many, `tc` ignored — all caught.

## Example

```verilog
DW_mult_pipe #(.a_width(8), .b_width(8), .num_stages(2), .stall_mode(1),
               .rst_mode(1), .op_iso_mode(0))
  u0 (.clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .product(product));
```
