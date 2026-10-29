# DW_reset_sync — coordinated clear of two clock domains

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_reset_sync.v`, `rtl/dw/DW_sync.v` |
| ChipWare | [CW_reset_sync](CW_reset_sync.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_reset_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Runs a clear sequence across a source domain (`clk_s`) and a destination
domain (`clk_d`) with a library-defined four-phase req/ack handshake. Either
side can start it (`clr_s` or `clr_d`). Each domain gets a one-cycle
`clr_sync_*` pulse when it should clear, a `clr_in_prog_*` level while the
sequence runs, and a one-cycle `clr_cmplt_*` pulse when it ends.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `f_sync_type` | 2 | `DW_sync` type for req into `clk_d` |
| `r_sync_type` | 2 | `DW_sync` type for ack and the destination request flag into `clk_s` |
| `clk_d_faster` | 1 | accepted and ignored |
| `reg_in_prog` | 1 | 1: `clr_in_prog_*` from state flops; 0: also high in the cycle that starts the phase |
| `tst_mode` | 0 | passed to the `DW_sync` instances |
| `verif_en` | 1 | accepted and ignored |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous clear, active low |
| `clr_s` | input | 1 | clear request from the source |
| `clr_sync_s` | output | 1 | source clear pulse |
| `clr_in_prog_s` | output | 1 | sequence in progress (source view) |
| `clr_cmplt_s` | output | 1 | sequence complete pulse (source) |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous clear, active low |
| `clr_d` | input | 1 | clear request from the destination |
| `clr_in_prog_d` | output | 1 | sequence in progress (destination view) |
| `clr_sync_d` | output | 1 | destination clear pulse |
| `clr_cmplt_d` | output | 1 | sequence complete pulse (destination) |
| `test` | input | 1 | scan select, to `DW_sync` |

## Behaviour
All of the handshake is library-defined:
- Idle source plus `clr_s`, or a request from `clr_d`: `clr_sync_s` pulses and req rises.
- Destination sees req: `clr_sync_d` pulses and ack rises. Source sees ack: req falls.
- Destination sees req fall: `clr_cmplt_d` pulses and ack falls. Source sees ack fall: `clr_cmplt_s` pulses and the source is idle.
- `clr_d` in an idle destination (no request pending) sets a request flag, carried back with ack and withdrawn when the sequence reaches the destination. `clr_s`/`clr_d` at other times are ignored.
- `reg_in_prog 1` takes `clr_in_prog_*` from state flops; `0` also raises them in the cycle that starts the phase.
- `clk_d_faster` and `verif_en` are ignored. `rst_*_n` asynchronous, `init_*_n` synchronous. Zero-delay simulation: metastability not modelled.

## Implementation
- Source: `busy`, `req` and two pulse flops; destination: `ack` and `dreq` flops with edge detection of the synchronized req.
- `DW_sync` `width 1` (req into `clk_d`, `f_sync_type`) and `DW_sync` `width 2` ({dreq, ack} into `clk_s`, `r_sync_type`).

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_reset_sync_ref` in `tests/spec/mem_ref.v` (explicit handshake state machine), 20,000 steps per variant; variants with `clk_s`/`clk_d` half periods 5/7 ns and 7/3 ns; random resets; all six outputs in `x_cover` (fewest steps at 1: clr_sync_s 1720, clr_in_prog_s 16611, clr_cmplt_s 1618, clr_sync_d 1329, clr_in_prog_d 8369, clr_cmplt_d 1306).
- Netlist: synthesis on SKY130 HD and Nangate45; 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| f_sync_type=2, r_sync_type=2, clk_d_faster=1, reg_in_prog=1, tst_mode=0, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 34 / 422.9 um^2 |
| f_sync_type=3, r_sync_type=1, clk_d_faster=1, reg_in_prog=0, tst_mode=1, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 46 / 593.1 um^2 |

- Planted bugs: in `DW_reset_sync.v`, the destination clear request is never withdrawn (`dreq <= (` without `~rise &`), config f_sync_type=2, r_sync_type=2, reg_in_prog=1; caught by the spec check (`results/controls.md`). The `DW_sync.v` control targets a file this block uses but is run on `DW_sync` only.

## Example
```verilog
DW_reset_sync #(.f_sync_type(2), .r_sync_type(2), .clk_d_faster(1),
                .reg_in_prog(1), .tst_mode(0), .verif_en(1)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(init_s_n), .clr_s(clr_s),
  .clr_sync_s(clr_sync_s), .clr_in_prog_s(clr_in_prog_s), .clr_cmplt_s(clr_cmplt_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .clr_d(clr_d),
  .clr_in_prog_d(clr_in_prog_d), .clr_sync_d(clr_sync_d), .clr_cmplt_d(clr_cmplt_d),
  .test(1'b0));
```
