# DW_sqrt_pipe — stallable pipelined integer square root

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_sqrt_pipe.v` plus `rtl/dw/DW_sqrt.v`, `rtl/dw/cip_pipe_reg.v` |
| ChipWare | [CW_sqrt_pipe](CW_sqrt_pipe.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_sqrt_pipe_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `root = floor(sqrt(a))` with DW_sqrt's semantics (`tc_mode = 1`
takes the root of |a|) and delivers it num_stages − 1 enabled clock edges after
`a` is applied.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 2 | width of `a` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement (root of \|a\|) |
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
| `a` | input | `width` | radicand |
| `root` | output | `(width+1)/2` | `floor(sqrt(a))` |

## Behaviour

- Latency and stall (library-defined): the result is valid num_stages − 1 enabled clock edges after the operands are applied. `stall_mode = 0`: the pipeline advances every cycle (`en` ignored); `stall_mode = 1`: all stages advance when `en = 1` and hold when `en = 0`. `num_stages = 1` is combinational.
- `rst_mode` (library-defined; the ChipWare table gives this encoding): 0 = no reset, 1 = asynchronous, 2 = synchronous, `rst_n` active low; reset clears the output pipeline to 0.
- `op_iso_mode`: accepted and ignored (operand isolation is a power optimisation; no functional effect).
- All `_pipe` blocks load on `en = 1` (the ChipWare tables variously describe `en` as active low or "0 = stall, 1 = load"; this library uses en = 1 = load).
- `tc_mode = 1` and a < 0: root of |a| (library-defined, as DW_sqrt; the public material does not say what a negative input gives).

## Implementation

- Combinational `DW_sqrt` (digit-by-digit restoring, one row per root bit) followed by num_stages − 1 output registers (`cip_pipe_reg`). circt-abc's default flow does not retime ([retiming](../retiming.md)).

## Verification

- Spec: `DW_sqrt_pipe_ref` in `tests/spec/dp_ref.v` (delays the operands and computes at the output with Verilog operators), 20,000-cycle random simulation with `en` biased to 0.7. No spec hook.
- Netlist: formal equivalence; for the 16-bit/4-stage configuration induction does not close, so it has an 8-cycle bounded proof plus 20,000-cycle gate-level simulation.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, tc_mode=0, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 32 / 284.0 um² |
| width=9, tc_mode=1, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | SIM_PASS | PASS / PASS | 58 / 519.2 um² |
| width=16, tc_mode=0, num_stages=4, stall_mode=1, rst_mode=0, op_iso_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 184 / 1641.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_sqrt_pipe.v` or `DW_sqrt.v`. The shared helper is covered:

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `cip_pipe_reg.v` (shared helper) | stall (`en`) ignored (`ld = 1'b1`) | run on DW_mult_pipe a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_sqrt_pipe_props.v` (port level, from the contract), harness `tests/formal/dp/DW_sqrt_pipe_fv.v`, settings `tests/formal/dp/DW_sqrt_pipe.formal.yaml`.
- What they check: exact latency (one arbitrary operand set, chosen by a free `pick` at an advancing edge, is at the output after exactly num_stages − 1 advancing edges and equals floor(sqrt(a)), written as the largest k with k·k ≤ a (|a| for tc_mode = 1)); stall_mode 0 advances every cycle whatever `en`, stall_mode 1 advances only on `en = 1` and the output holds on `en = 0`; rst_mode 0 ignores `rst_n` (a tracked set survives it), 1 forces the output to 0 while `rst_n` is low (asynchronous, which the simulation testbench cannot see), 2 leaves the output alone until the edge; after a reset the output stays 0 until the first post-reset operands arrive (every stage cleared); num_stages = 1 is checked combinationally; op_iso_mode has no effect (the same properties at 0 and 1).
- Configurations: the manifest ones, {8, 0, 2, 1, 1, 0}, {9, 1, 3, 0, 2, 0}, {16, 0, 4, 1, 0, 0}, plus {7, 1, 1, 1, 1, 1} (combinational) (width, tc_mode, num_stages, stall_mode, rst_mode, op_iso_mode).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_sqrt_pipe`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`): 5: stall_mode 0 stalling on `en = 0`, one stage short, tc_mode ignored, stall ignored in stall_mode 1, wrong trial subtrahend in DW_sqrt — all caught.

## Example

```verilog
DW_sqrt_pipe #(.width(8), .tc_mode(0), .num_stages(2), .stall_mode(1),
               .rst_mode(1), .op_iso_mode(0))
  u0 (.clk(clk), .rst_n(rst_n), .en(en), .a(a), .root(root));
```
