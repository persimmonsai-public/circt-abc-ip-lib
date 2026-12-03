# DW_data_sync_1c — filtered single-clock data-bus synchronizer with skew measurement

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_data_sync_1c.v` plus `DW_sync` |
| ChipWare | [CW_data_sync_1c](CW_data_sync_1c.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_data_sync_1c_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Synchronizes a `width`-bit bus `data_s` into `clk_d` through a `DW_sync`,
then filters it: a change is accepted only once the synchronized bus has held
its value for `filt_d` `clk_d` edges. On acceptance `data_d` is updated,
`data_avail_d` pulses, and `max_skew_d` reports how many edges separated the
first and last change of the transition. The ChipWare table names `filt_d` the
"filter time" and `max_skew_d` a "max skew detector for data_s bus
transition"; the rest is this library's.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | bus width |
| `f_sync_type` | 2 | synchronizer type (see [`DW_sync`](DW_sync.md)) |
| `filt_size` | 1 | width of `filt_d`; `max_skew_d` is `filt_size+1` bits |
| `tst_mode` | 0 | passed to `DW_sync` (scan register) |
| `verif_en` | 1 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | asynchronous reset, active low |
| `init_d_n` | input | 1 | synchronous reset, active low |
| `data_s` | input | `width` | source bus |
| `filt_d` | input | `filt_size` | filter time, in `clk_d` edges |
| `test` | input | 1 | scan test input, to `DW_sync` |
| `data_avail_d` | output | 1 | one-cycle pulse: `data_d` updated |
| `data_d` | output | `width` | filtered, synchronized bus |
| `max_skew_d` | output | `filt_size+1` | skew of the last accepted transition, in `clk_d` edges |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `data_s` goes through a `DW_sync` (`f_sync_type` stages, `tst_mode` scan) to the synchronized bus s.
- A transition starts when s changes and ends once s has held its value for `filt_d` `clk_d` edges in a row (`filt_d = 0`: at the edge where the change is seen).
- At that edge, if s differs from `data_d`: `data_d` takes s, `data_avail_d` pulses for one cycle (from a flop), and `max_skew_d` records the number of `clk_d` edges between the transition's first and last change (0 when every bit moved together; saturates at 2^(filt_size+1)−1).
- A transition that returns to the old `data_d` value (a glitch) is dropped.
- Simulation is zero-delay; metastability is not modelled.
- `rst_d_n` asynchronous, `init_d_n` synchronous; both active low, both clear every register (`data_d` = 0). `verif_en` is accepted and ignored.

## Implementation

- A `width`-bit `DW_sync` (`f_sync_type`, `tst_mode`, `verif_en`) followed by change detection against the previous synchronized value.
- Saturating counters for edges since the last change (`filt_size+1` bits) and since the transition's first change; registers for `data_d`, `max_skew_d` and `data_avail_d`.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_data_sync_1c_ref` in `tests/spec/mem_ref.v`, random simulation. The `x_sticky` hook option holds `data_s`/`filt_d` for random stretches; two `data_s` change rates (0.01 and 0.06 per step) are the variants, so transitions both settle and overlap. `test` tied low. Coverage: `data_avail_d`. Gate-level simulation changes inputs 2 ns after the falling edge (`edge_offset: 2`): with `f_sync_type = 1` the first synchronizer stage samples `data_s` on that edge, and changing it on the edge raced the flop (a false mismatch in the 2026-10-28 regression).
- Manifest configurations (`tests/manifest.d/mem.yaml`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, f_sync_type=2, filt_size=1, tst_mode=0, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 117 / 1571.5 um² |
| width=4, f_sync_type=1, filt_size=3, tst_mode=1, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 122 / 1476.4 um² |
| width=6, f_sync_type=0, filt_size=2, tst_mode=0, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 93 / 1088.5 um² |
| width=3, f_sync_type=3, filt_size=4, tst_mode=0, verif_en=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 119 / 1450.1 um² |

- Planted bugs (`tests/controls.d/mem.yaml`), in `DW_data_sync_1c.v`: "filter one edge too long" (width=4, filt_size=3) and "skew measured to the end of the filter time, not to the last change" (width=8, filt_size=1). Not yet run through `flow/controls.py`. The `DW_sync.v` bug "falling-edge first stage of f_sync_type 1 bypassed" (run on `DW_sync`) touches a file this block uses.

## Example

```verilog
DW_data_sync_1c #(.width(8), .f_sync_type(2), .filt_size(1), .tst_mode(0),
                  .verif_en(1)) u0 (
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(1'b1), .data_s(data_s),
  .filt_d(filt_d), .test(1'b0), .data_avail_d(data_avail_d), .data_d(data_d),
  .max_skew_d(max_skew_d));
```
