# DW_div_pipe — stallable pipelined divider

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_div_pipe.v` plus `rtl/dw/DW_div.v`, `rtl/dw/cip_pipe_reg.v` |
| ChipWare | [CW_div_pipe](CW_div_pipe.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_div_pipe_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Divides `a` by `b` with DW_div's semantics (`tc_mode`, `rem_mode` and the
divide-by-zero outputs as documented in `rtl/dw/DW_div.v`) and delivers
`quotient`, `remainder` and `divide_by_0` num_stages − 1 enabled clock
edges after the operands are applied. The ChipWare wrapper CW_div_pipe accepts
an `arch` parameter and ignores it.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` and `quotient` |
| `b_width` | 8 | width of `b` and `remainder` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement (quotient rounds toward 0) |
| `rem_mode` | 1 | 1 = remainder (sign of `a`), 0 = modulus (sign of `b`) |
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
| `a` | input | `a_width` | dividend |
| `b` | input | `b_width` | divisor |
| `quotient` | output | `a_width` | quotient |
| `remainder` | output | `b_width` | remainder or modulus (`rem_mode`) |
| `divide_by_0` | output | 1 | `b == 0` |

## Behaviour

- Latency and stall (library-defined): the result is valid num_stages − 1 enabled clock edges after the operands are applied. `stall_mode = 0`: the pipeline advances every cycle (`en` ignored); `stall_mode = 1`: all stages advance when `en = 1` and hold when `en = 0`. `num_stages = 1` is combinational.
- `rst_mode` (library-defined; the ChipWare table gives this encoding): 0 = no reset, 1 = asynchronous, 2 = synchronous, `rst_n` active low; reset clears the output pipeline to 0.
- `op_iso_mode`: accepted and ignored (operand isolation is a power optimisation; no functional effect).
- All `_pipe` blocks load on `en = 1` (the ChipWare tables variously describe `en` as active low or "0 = stall, 1 = load"; this library uses en = 1 = load).
- `rem_mode = 1`: remainder takes `a`'s sign (Verilog `%`); `rem_mode = 0`: modulus, takes `b`'s sign (floor sense) — from DW_div.
- Divide by zero (library-defined, from DW_div): `quotient` = all ones (unsigned) or the saturated value of `a`'s sign (signed); `remainder` = `a`'s low bits.

## Implementation

- Combinational `DW_div` (restoring array, one subtract-and-select row per quotient bit) followed by num_stages − 1 output registers (`cip_pipe_reg`) carrying `{quotient, remainder, divide_by_0}`. circt-abc's default flow does not retime ([retiming](../retiming.md)), so the critical path is that of the combinational divider.

## Verification

- Spec: `DW_div_pipe_ref` in `tests/spec/dp_ref.v` (delays the operands and computes at the output with Verilog operators), 20,000-cycle random simulation with `en` biased to 0.7. No spec hook.
- Netlist: formal equivalence; the `sim_only` 16/8-bit configuration is gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, tc_mode=0, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 203 / 1687.9 um² |
| a_width=8, b_width=4, tc_mode=1, rem_mode=0, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | SIM_PASS | PASS / PASS | 228 / 1780.5 um² |
| a_width=8, b_width=8, tc_mode=1, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | SIM_PASS | PASS / PASS | 260 / 2077.0 um² |
| a_width=16, b_width=8, tc_mode=1, rem_mode=1, num_stages=4, stall_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 813 / 7058.0 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_div_pipe.v` or `DW_div.v`. The shared helper is covered:

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `cip_pipe_reg.v` (shared helper) | stall (`en`) ignored (`ld = 1'b1`) | run on DW_mult_pipe a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_div_pipe_props.v` (port level, from the contract), harness `tests/formal/dp/DW_div_pipe_fv.v`, settings `tests/formal/dp/DW_div_pipe.formal.yaml`.
- What they check: exact latency (one arbitrary operand set, chosen by a free `pick` at an advancing edge, is at the output after exactly num_stages − 1 advancing edges and equals the contract's result: quotient toward zero (−2^(a_width−1) / −1 wraps), remainder with a's sign (rem_mode 1) or modulus with b's sign (rem_mode 0), divide_by_0 = (b = 0) with quotient all ones / saturated by a's sign and remainder = a's low bits); stall_mode 0 advances every cycle whatever `en`, stall_mode 1 advances only on `en = 1` and the output holds on `en = 0`; rst_mode 0 ignores `rst_n` (a tracked set survives it), 1 forces the output to 0 while `rst_n` is low (asynchronous, which the simulation testbench cannot see), 2 leaves the output alone until the edge; after a reset the output stays 0 until the first post-reset operands arrive (every stage cleared); num_stages = 1 is checked combinationally; op_iso_mode has no effect (the same properties at 0 and 1).
- Configurations: the manifest ones, {8, 8, 0, 1, 2, 1, 1, 0}, {8, 4, 1, 0, 3, 0, 2, 0}, {8, 8, 1, 1, 2, 1, 0, 0}, plus {5, 3, 1, 0, 1, 1, 1, 1} (combinational), {5, 4, 0, 0, 4, 1, 1, 0}, {10, 5, 1, 1, 4, 1, 1, 0} and {4, 7, 1, 0, 2, 1, 0, 0} (b_width > a_width, also in the manifest) (a_width, b_width, tc_mode, rem_mode, num_stages, stall_mode, rst_mode, op_iso_mode). The manifest's `sim_only` 16/8-bit configuration did not prove within 600 s; the 10/5-bit one has the same class and is proven, and the 16/8-bit one itself passes BMC to depth 8 with bitwuzla (about 4 min; yices did not reach depth 5 in 30 min). An 8-bit configuration proves in a few seconds.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_div_pipe`): PROVEN (abc pdr, no helper invariants) and COVERED at all six.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`): 6: synchronous reset made asynchronous, reset not passed to the pipeline, divide_by_0 lost, rem_mode 0 giving the remainder, wrong modulus fix-up in DW_div, unsigned divide-by-zero quotient 0 — all caught.

## Example

```verilog
DW_div_pipe #(.a_width(8), .b_width(8), .tc_mode(0), .rem_mode(1), .num_stages(2),
              .stall_mode(1), .rst_mode(1), .op_iso_mode(0))
  u0 (.clk(clk), .rst_n(rst_n), .en(en), .a(a), .b(b),
      .quotient(quotient), .remainder(remainder), .divide_by_0(divide_by_0));
```
