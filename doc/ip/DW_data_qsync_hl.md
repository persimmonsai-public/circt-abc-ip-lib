# DW_data_qsync_hl — quasi-synchronous data-bus transfer, fast source to slow destination

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_data_qsync_hl.v` plus `cip_qsync` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_data_qsync_hl_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Transfers a `width`-bit word between two related (quasi-synchronous) clocks,
the source clock being faster than (`clk_ratio` times) the destination
clock. Because the clocks are related there are no synchronizer flops: a send
flips a toggle in the source domain, and each toggle change seen at a `clk_d`
edge loads `data_d` and pulses `data_avail_d`. In this variant `data_s` is
always registered and `data_d` is always a register.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `clk_ratio` | 2 | clock ratio; accepted and ignored |
| `tst_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous reset, active low |
| `send_s` | input | 1 | send request (captures `data_s`) |
| `data_s` | input | `width` | source data |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous reset, active low |
| `data_avail_d` | output | 1 | one-cycle pulse: new `data_d` |
| `data_d` | output | `width` | received data |
| `test` | input | 1 | accepted and ignored |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `send_s = 1` at a `clk_s` edge flips a toggle and captures `data_s` into a holding register (always, for `_hl`).
- Each toggle change seen at a `clk_d` edge pulses `data_avail_d` for one cycle (from a flop) and loads `data_d` from the holding register (always registered, for `_hl`).
- Sends must be at least one `clk_d` period apart: two sends inside one `clk_d` period flip the toggle back and are both lost.
- `clk_ratio`, `tst_mode` and `test` are accepted and ignored: the clocks are related, so the transfer needs no synchronizer to scan or to size.
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain, active low; both clear the toggle and data registers (`data_d` = 0).
- `verif_en`: not a parameter of this block.

## Implementation

- A `cip_qsync` instance with `reg_s = 1`, `reg_d = 1`: source toggle + holding register on `clk_s`; on `clk_d` a "seen" flop, a `data_avail_d` flop and a `data_d` register.
- No synchronizer flops (no `DW_sync` instance).

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_data_qsync_hl_ref` (over `qsync_ref`) in `tests/spec/mem_ref.v`, random simulation with clock half periods `clk_s`/`clk_d` 2/4 and 1/3 ns as variants; `send_s` bias 0.08; `test` tied low. Coverage: `data_avail_d`.
- Manifest configurations (`tests/manifest.d/mem.yaml`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, clk_ratio=2, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 44 / 668.1 um² |
| width=3, clk_ratio=3, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 24 / 330.3 um² |

- Planted bugs (`tests/controls.d/mem.yaml`), both in `cip_qsync.v`: "send sets the toggle instead of flipping it (only the first send is delivered)", run on this block (width=8, clk_ratio=2); "reg_data_d = 0 still registers data_d", run on `DW_data_qsync_lh`. Not yet run through `flow/controls.py`.

## Example

```verilog
DW_data_qsync_hl #(.width(8), .clk_ratio(2), .tst_mode(0)) u0 (
  .clk_s(clk_fast), .rst_s_n(rst_s_n), .init_s_n(1'b1), .send_s(send_s), .data_s(data_s),
  .clk_d(clk_slow), .rst_d_n(rst_d_n), .init_d_n(1'b1),
  .data_avail_d(data_avail_d), .data_d(data_d), .test(1'b0));
```
