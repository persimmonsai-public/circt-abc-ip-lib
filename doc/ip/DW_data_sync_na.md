# DW_data_sync_na — data-bus synchronizer without acknowledge

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_data_sync_na.v` plus `DW_sync` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_data_sync_na_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Carries a `width`-bit word from `clk_s` to an unrelated `clk_d`. `send_s`
captures `data_s` into a holding register and flips a request toggle; the
toggle crosses through a `DW_sync`, and each change seen in `clk_d` loads
`data_d` and pulses `data_avail_d`. There is no handshake back to the source.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `f_sync_type` | 2 | synchronizer type of the toggle crossing (see [`DW_sync`](DW_sync.md)) |
| `tst_mode` | 0 | passed to `DW_sync` (scan register) |
| `verif_en` | 2 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous reset, active low |
| `send_s` | input | 1 | send: capture `data_s` and flip the toggle |
| `data_s` | input | `width` | source data |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous reset, active low |
| `test` | input | 1 | scan test input, to `DW_sync` |
| `data_avail_d` | output | 1 | one-cycle pulse: new `data_d` |
| `data_d` | output | `width` | received data |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `send_s = 1` at a `clk_s` edge captures `data_s` into a holding register and flips a toggle.
- Each toggle change seen in `clk_d` loads `data_d` and pulses `data_avail_d` for one `clk_d` cycle; both come from flops, so they change together.
- No handshake: sends must be spaced by at least the synchronizer latency (plus a `clk_d` cycle); sends closer together can be lost or delivered with the newer data.
- Simulation is zero-delay, so metastability is not modelled; the synchronizer is N flops.
- `rst_*_n` asynchronous, `init_*_n` synchronous resets, per domain. `verif_en` is ignored; `tst_mode`/`test` go to the `DW_sync` instance.

## Implementation

- Source: holding register and toggle flop on `clk_s`.
- Crossing: a 1-bit `DW_sync` (`f_sync_type`, `tst_mode`, `verif_en = 0`) on `clk_d`.
- Destination: toggle-history flop, `data_avail_d` flop and `data_d` register on `clk_d`.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_data_sync_na_ref` in `tests/spec/mem_ref.v`, random simulation with clock half periods `clk_s`/`clk_d` 5/7 and 7/3 ns as variants; `send_s` bias 0.1. Coverage: `data_avail_d` (fewest steps at 1: 3787).
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, f_sync_type=2, tst_mode=0, verif_en=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 47 / 730.7 um^2 |
| width=16, f_sync_type=3, tst_mode=1, verif_en=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 87 / 1347.5 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`): none target this block. The `DW_sync.v` bug "falling-edge first stage of f_sync_type 1 bypassed" (run on `DW_sync`) touches a file this block uses.

## Example

```verilog
DW_data_sync_na #(.width(8), .f_sync_type(2), .tst_mode(0), .verif_en(2)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(1'b1), .send_s(send_s), .data_s(data_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(1'b1), .test(1'b0),
  .data_avail_d(data_avail_d), .data_d(data_d));
```
