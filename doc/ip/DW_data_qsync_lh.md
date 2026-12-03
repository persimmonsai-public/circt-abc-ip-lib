# DW_data_qsync_lh — quasi-synchronous data-bus transfer, slow source to fast destination

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_data_qsync_lh.v` plus `cip_qsync` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_data_qsync_lh_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Transfers a `width`-bit word between two related (quasi-synchronous) clocks,
the destination clock being faster than (`clk_ratio` times) the source clock.
There are no synchronizer flops: a send flips a toggle in the source domain,
and each toggle change seen at a `clk_d` edge pulses `data_avail_d`.
`reg_data_s` and `reg_data_d` choose whether the source data is captured and
whether `data_d` is a destination register.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `clk_ratio` | 2 | clock ratio; accepted and ignored |
| `reg_data_s` | 1 | 1: `data_s` captured on `send_s`; 0: not registered (hold `data_s` until taken) |
| `reg_data_d` | 1 | 1: `data_d` is a destination register; 0: `data_d` is the source value itself |
| `tst_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous reset, active low |
| `send_s` | input | 1 | send request |
| `data_s` | input | `width` | source data |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous reset, active low |
| `data_avail_d` | output | 1 | one-cycle pulse: new data available |
| `data_d` | output | `width` | received data |
| `test` | input | 1 | accepted and ignored |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `send_s = 1` at a `clk_s` edge flips a toggle and, with `reg_data_s = 1`, captures `data_s` into a holding register. With `reg_data_s = 0`, `data_s` itself is transferred and must stay stable until it has been taken.
- Each toggle change seen at a `clk_d` edge pulses `data_avail_d` for one cycle (from a flop) and, with `reg_data_d = 1`, loads `data_d`. With `reg_data_d = 0`, `data_d` is the holding register / `data_s` itself.
- Sends must be at least one `clk_d` period apart: two sends inside one `clk_d` period flip the toggle back and are both lost.
- `clk_ratio`, `tst_mode` and `test` are accepted and ignored: the clocks are related, so no synchronizer is needed.
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain, active low.

## Implementation

- A `cip_qsync` instance with `reg_s = reg_data_s`, `reg_d = reg_data_d`: source toggle + holding register on `clk_s`; on `clk_d` a "seen" flop, a `data_avail_d` flop and a data register (its output is used only when `reg_data_d = 1`; with `reg_data_s = 0` the holding register is not used either).
- No synchronizer flops (no `DW_sync` instance).

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_data_qsync_lh_ref` (over `qsync_ref`) in `tests/spec/mem_ref.v`, random simulation with clock half periods `clk_s`/`clk_d` 4/2 and 3/1 ns as variants; `data_s` sticky (`x_sticky` 0.02: a new random value with probability 0.02 per step, else held); `send_s` bias 0.1; `test` tied low. Coverage: `data_avail_d`.
- Manifest configurations (`tests/manifest.d/mem.yaml`), every `reg_data_s`/`reg_data_d` combination:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, clk_ratio=2, reg_data_s=1, reg_data_d=1, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 44 / 668.1 um² |
| width=5, clk_ratio=3, reg_data_s=0, reg_data_d=1, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 21 / 287.8 um² |
| width=4, clk_ratio=2, reg_data_s=1, reg_data_d=0, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 18 / 255.2 um² |
| width=6, clk_ratio=3, reg_data_s=0, reg_data_d=0, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 9 / 111.4 um² |

- Planted bugs (`tests/controls.d/mem.yaml`), both in `cip_qsync.v`: "reg_data_d = 0 still registers data_d", run on this block (width=4, reg_data_s=1, reg_data_d=0); "send sets the toggle instead of flipping it", run on `DW_data_qsync_hl`. Not yet run through `flow/controls.py`.

## Example

```verilog
DW_data_qsync_lh #(.width(8), .clk_ratio(2), .reg_data_s(1), .reg_data_d(1),
                   .tst_mode(0)) u0 (
  .clk_s(clk_slow), .rst_s_n(rst_s_n), .init_s_n(1'b1), .send_s(send_s), .data_s(data_s),
  .clk_d(clk_fast), .rst_d_n(rst_d_n), .init_d_n(1'b1),
  .data_avail_d(data_avail_d), .data_d(data_d), .test(1'b0));
```
