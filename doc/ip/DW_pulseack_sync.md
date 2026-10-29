# DW_pulseack_sync — event synchronizer with acknowledge

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_pulseack_sync.v`, `rtl/dw/DW_sync.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_pulseack_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Carries events from `clk_s` to `clk_d` with a toggle handshake and returns an
acknowledge. An event while idle flips a request toggle and sets `busy_s`;
the destination turns each toggle change into an `event_d` pulse and sends
an acknowledge toggle back. When the acknowledge arrives, `ack_s` pulses and
`busy_s` clears. There is no ChipWare wrapper (not in the chisel tables).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `reg_event` | 1 | 1: `event_d` from a `clk_d` flop; 0: the edge detector itself |
| `reg_ack` | 1 | 1: `ack_s` from a `clk_s` flop (one cycle later); 0: the edge detector |
| `ack_delay` | 0 | 0: acknowledge toggle = synchronized request; 1: its `clk_d`-registered copy |
| `f_sync_type` | 2 | `DW_sync` type for the forward (request) path |
| `r_sync_type` | 2 | `DW_sync` type for the return (acknowledge) path |
| `tst_mode` | 0 | passed to both `DW_sync` instances |
| `verif_en` | 1 | accepted and ignored |
| `pulse_mode` | 0 | 0 every cycle with `event_s = 1`; 1 rising edge; 2 falling edge; 3 any edge |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous clear, active low |
| `event_s` | input | 1 | source event |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous clear, active low |
| `test` | input | 1 | scan select, to `DW_sync` |
| `busy_s` | output | 1 | a request is in flight |
| `ack_s` | output | 1 | acknowledge pulse in `clk_s` |
| `event_d` | output | 1 | event pulse in `clk_d` |

## Behaviour
- Event detection as `DW_pulse_sync` (`pulse_mode` 0..3) (library-defined).
- An event while `busy_s` is dropped (library-defined).
- The acknowledge toggle is the synchronized request (`ack_delay 0`) or its `clk_d`-registered copy (`ack_delay 1`), returned through `r_sync_type` (library-defined).
- `ack_s` pulses when the acknowledge arrives (`reg_ack 1`: from a flop), and `busy_s` clears (library-defined).
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain. `verif_en` ignored. Zero-delay simulation: metastability not modelled.

## Implementation
- Source: event edge detector, request toggle, `busy` flop, acknowledge edge detector with optional output flop.
- Two `DW_sync` instances (`width 1`): forward request into `clk_d` (`f_sync_type`), acknowledge back into `clk_s` (`r_sync_type`).

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_pulseack_sync_ref` in `tests/spec/mem_ref.v` (explicit handshake state machine), 20,000 steps per variant; variants with `clk_s`/`clk_d` half periods 5/7 ns and 7/3 ns; random resets; `x_cover: [busy_s, ack_s, event_d]` (fewest steps at 1: busy_s 20730, ack_s 4413, event_d 3645).
- Netlist: synthesis on SKY130 HD and Nangate45; 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| reg_event=1, reg_ack=1, ack_delay=0, f_sync_type=2, r_sync_type=2, tst_mode=0, verif_en=1, pulse_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 26 / 349.1 um^2 |
| reg_event=0, reg_ack=0, ack_delay=1, f_sync_type=3, r_sync_type=1, tst_mode=1, verif_en=1, pulse_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 38 / 445.4 um^2 |
| reg_event=1, reg_ack=0, ack_delay=1, f_sync_type=1, r_sync_type=2, tst_mode=0, verif_en=1, pulse_mode=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 28 / 364.1 um^2 |

- Planted bugs: none in `tests/controls.d/mem.yaml` target `DW_pulseack_sync.v`. The `DW_sync.v` control (falling-edge stage bypassed) targets a file this block uses but is run on `DW_sync` only.

## Example
```verilog
DW_pulseack_sync #(.reg_event(1), .reg_ack(1), .ack_delay(0), .f_sync_type(2),
                   .r_sync_type(2), .tst_mode(0), .verif_en(1), .pulse_mode(0)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(init_s_n), .event_s(event_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .test(1'b0),
  .busy_s(busy_s), .ack_s(ack_s), .event_d(event_d));
```
