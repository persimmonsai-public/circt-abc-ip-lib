# DW_shifter — combined arithmetic and barrel shifter

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_shifter.v` (self-contained, no helpers) |
| ChipWare | [CW_shifter](CW_shifter.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_shifter_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Shifts (`sh_mode = 1`) or rotates (`sh_mode = 0`) `data_in` by `sh`, which is
unsigned (`sh_tc = 0`) or two's complement (`sh_tc = 1`): sh ≥ 0 moves data
left, sh < 0 moves it right by −sh. `inv_mode` selects the padding value and
optional inversion of the input.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 8 | width of `data_in` / `data_out` |
| `sh_width` | 3 | width of `sh` |
| `inv_mode` | 0 | bit 0 = padding bit value, bit 1 = invert `data_in` before shifting (library-defined) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data_in` | input | `data_width` | data |
| `data_tc` | input | 1 | 1 = data is two's complement (sign fill on right shifts) |
| `sh` | input | `sh_width` | shift amount |
| `sh_tc` | input | 1 | 1 = `sh` is two's complement |
| `sh_mode` | input | 1 | 1 = arithmetic shift, 0 = barrel (rotate) |
| `data_out` | output | `data_width` | result |

## Behaviour

- `sh_mode` (library-defined): 1 = arithmetic shift, 0 = barrel (rotate).
- `inv_mode` (library-defined): bit 0 = padding value (0/1) for vacated positions; bit 1 = `data_in` inverted before shifting; `data_out` is never inverted.
- Arithmetic shifts: vacated positions take the padding bit, except that right shifts with `data_tc = 1` fill with the (possibly inverted) data's sign bit.
- Negative `sh` with `sh_tc = 1` moves the other way by its magnitude.
- Shifts of `data_width` or more leave only fill; rotation amounts are taken mod `data_width`.

## Implementation

- Right moves are left moves of the bit-reversed word. The shift path is a masked `<<` with fill; the rotate path is a log-depth rotator (stage k rotates left by 2^k mod width).

## Verification

- Spec: `DW_shifter_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_width=8, sh_width=3, inv_mode=0 | PROVEN | PASS / PASS | 59 / 479.2 um² |
| data_width=8, sh_width=4, inv_mode=1 | PROVEN | PASS / PASS | 79 / 573.0 um² |
| data_width=12, sh_width=4, inv_mode=2 | PROVEN | PASS / PASS | 88 / 784.5 um² |
| data_width=5, sh_width=3, inv_mode=3 | PROVEN | PASS / PASS | 53 / 354.1 um² |
| data_width=32, sh_width=6, inv_mode=0 | PROVEN | PASS / PASS | 338 / 3459.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_shifter.v` | inv_mode padding ignored (fill `1'b0`) | data_width=8, sh_width=4, inv_mode=1 | caught |

## Example

```verilog
DW_shifter #(.data_width(8), .sh_width(3), .inv_mode(0))
  u0 (.data_in(data_in), .data_tc(data_tc), .sh(sh), .sh_tc(sh_tc),
      .sh_mode(sh_mode), .data_out(data_out));
```
