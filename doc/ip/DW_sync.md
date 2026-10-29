# DW_sync — multi-bit synchronizer with optional scan register

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_sync.v` |
| ChipWare | [CW_sync](CW_sync.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Passes `data_s`, coming from another clock domain, through a chain of flops
clocked by `clk_d`. `f_sync_type` sets the number and kind of stages. The
blocks `DW_pulse_sync`, `DW_pulseack_sync`, `DW_gray_sync`, `DW_reset_sync`,
`DW_data_sync`, `DW_data_sync_na` and `DW_data_sync_1c` instantiate it
(`DW_data_qsync_hl`/`_lh` and `DW_fifoctl_s2_sf` do not).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | bus width |
| `f_sync_type` | 2 | 0 no flops; 1 falling-edge then rising-edge flop; 2/3/4 that many rising-edge flops; the RTL uses `f_sync_type % 8`, so 5..7 act as 4 (and 8 acts as 0, 9 as 1, ...) |
| `tst_mode` | 0 | 1: add a falling-edge scan register selected by `test` |
| `verif_en` | 1 | accepted and ignored (no metastability modelling) |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | asynchronous reset, active low |
| `init_d_n` | input | 1 | synchronous clear, active low |
| `data_s` | input | `width` | source-domain data |
| `test` | input | 1 | scan select (used only with `tst_mode = 1`) |
| `data_d` | output | `width` | synchronized data |

## Behaviour
- `f_sync_type` encoding is taken from the chisel-chipware table: 0 = `data_d = data_s`; 1 = falling-edge then rising-edge flop; 2/3/4 = that many rising-edge flops. The RTL decodes `f_sync_type % 8`, so 5..7 act as 4 and values of 8 and above wrap (8 acts as 0, 9 as 1, ...) (library-defined; the family page's "values above 4 act as 4" holds only for 5..7). Only 0..4 are exercised by the manifest.
- `tst_mode 1`: a falling-edge scan register samples `data_s`; while `test = 1` it, not `data_s`, feeds the chain. With `tst_mode 0`, `test` is ignored (library-defined).
- `rst_d_n` clears every flop asynchronously; `init_d_n` clears them synchronously, each on its own edge (library-defined).
- Simulation is zero-delay: the destination sees a value exactly N clock edges after launch; metastability and MTBF are not modelled, and synchronizer constraints are not applied by this flow.

## Implementation
- Optional negedge scan register (`g_scan`), optional negedge first stage (`f_sync_type 1`), then a rising-edge shift register of 0..4 stages.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_sync_ref` in `tests/spec/mem_ref.v` (values through delay lines), phased stimulus so no input changes on a clock edge; data compared every step. One `x_variant` (`tie_low: []`), so the spec check drives `test` randomly (5 configs x 1 variant x 20,000 steps, `doc/families/mem.md`).
- Netlist: the generic gate-level simulation runs with `test` tied low (`tie_low: [test]`), because the generic testbench changes inputs on the falling edge where the scan register samples.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, f_sync_type=2, tst_mode=0, verif_en=1 | SIM_PASS | PASS / PASS | 33 / 500.5 um^2 |
| width=4, f_sync_type=1, tst_mode=1, verif_en=1 | SIM_PASS | PASS / PASS | 34 / 399.1 um^2 |
| width=8, f_sync_type=3, tst_mode=0, verif_en=1 | SIM_PASS | PASS / PASS | 49 / 750.7 um^2 |
| width=4, f_sync_type=4, tst_mode=1, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 50 / 649.4 um^2 |
| width=4, f_sync_type=0, tst_mode=0, verif_en=1 | SIM_PASS | PASS / PASS | 0 / 0.0 um^2 |

- Planted bugs: `tests/controls.d/mem.yaml` bypasses the falling-edge first stage of `f_sync_type 1` (`assign first = din;`) in `DW_sync.v`, config width=4, f_sync_type=1, tst_mode=1; the spec check reports FAIL (caught, `results/controls.md`). The other CDC blocks instantiate `DW_sync.v`, but this control is run on `DW_sync` only.

## Example
```verilog
DW_sync #(.width(8), .f_sync_type(2), .tst_mode(0), .verif_en(1)) u0 (
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n),
  .data_s(data_s), .test(1'b0), .data_d(data_d));
```
