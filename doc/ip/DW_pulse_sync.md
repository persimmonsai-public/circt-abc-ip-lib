# DW_pulse_sync — toggle-based event (pulse) synchronizer

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_pulse_sync.v`, `rtl/dw/DW_sync.v` |
| ChipWare | [CW_pulse_sync](CW_pulse_sync.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_pulse_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Carries events from `clk_s` to `clk_d`. The source flips a toggle flop for
each detected event on `event_s`; the toggle crosses through `DW_sync`, and
each toggle change seen in `clk_d` becomes a one-cycle `event_d` pulse.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `reg_event` | 1 | 1: `event_d` from a flop (one `clk_d` cycle later); 0: the edge detector itself |
| `f_sync_type` | 2 | `DW_sync` stage type for the toggle |
| `tst_mode` | 0 | passed to `DW_sync` |
| `verif_en` | 1 | accepted and ignored |
| `pulse_mode` | 0 | 0 every `clk_s` cycle with `event_s = 1`; 1 rising edge; 2 falling edge; 3 any edge |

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
| `event_d` | output | 1 | one-`clk_d`-cycle pulse per event |

## Behaviour
- `pulse_mode` (sampled on `clk_s`): 0 = every cycle with `event_s = 1`; 1 = rising edge; 2 = falling edge; 3 = any edge (library-defined).
- `reg_event 1` takes `event_d` from a flop (one cycle later); `0` takes the edge detector itself (library-defined).
- Events closer together than the synchronizer latency can merge: two toggles in one `clk_d` cycle cancel (library-defined).
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain. `verif_en` ignored; `tst_mode`/`test` go to `DW_sync`.
- Zero-delay simulation: metastability not modelled.

## Implementation
- Source: `event_s` delay flop and a toggle flop; `DW_sync` (`width 1`) into `clk_d`; destination: a flop of the synchronized toggle, XOR edge detector, optional output flop.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_pulse_sync_ref` in `tests/spec/mem_ref.v` (event counts through delay lines), 20,000 steps per variant; variants with `clk_s`/`clk_d` half periods 5/7 ns and 7/3 ns; `x_cover: [event_d]` (fewest steps at 1: 5991).
- Netlist: synthesis on SKY130 HD and Nangate45; 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| reg_event=1, f_sync_type=2, tst_mode=0, verif_en=1, pulse_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 12 / 173.9 um^2 |
| reg_event=0, f_sync_type=3, tst_mode=0, verif_en=1, pulse_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 15 / 206.4 um^2 |
| reg_event=1, f_sync_type=1, tst_mode=1, verif_en=1, pulse_mode=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 21 / 251.5 um^2 |
| reg_event=0, f_sync_type=2, tst_mode=0, verif_en=1, pulse_mode=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 13 / 188.9 um^2 |

- Planted bugs: in `DW_pulse_sync.v`, `pulse_mode 2` detects the rising instead of the falling edge (config reg_event=1, f_sync_type=1, tst_mode=1, pulse_mode=2); caught by the spec check (`results/controls.md`). The `DW_sync.v` control (falling-edge stage bypassed) targets a file this block uses but is run on `DW_sync` only.

## Example
```verilog
DW_pulse_sync #(.reg_event(1), .f_sync_type(2), .tst_mode(0), .verif_en(1), .pulse_mode(0)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(init_s_n), .event_s(event_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n),
  .test(1'b0), .event_d(event_d));
```
