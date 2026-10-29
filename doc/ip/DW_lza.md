# DW_lza — leading-zero anticipator for a − b

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_lza.v` (self-contained, no helpers) |
| ChipWare | [CW_lza](CW_lza.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lza_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Returns the number of leading zeros of the `width`-bit difference |a − b|
(`a`, `b` unsigned), saturated at `width − 1`. A real anticipator may be one
position short; this one is exact, which lies inside that tolerance.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 7 | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | minuend (unsigned) |
| `b` | input | `width` | subtrahend (unsigned) |
| `count` | output | `$clog2(width)` | leading zeros of \|a − b\| |

## Behaviour

- `count` = exact leading zeros of |a − b|, saturated at `width − 1`: `a == b` and `a − b == 1` both give `width − 1`.
- `a < b` is outside the public definition; |a − b| is used (library-defined).
- Exact count, not an anticipator: within an anticipator's one-off tolerance.

## Implementation

- Subtract (b − a when the difference is negative), then a leading-zero count loop.

## Verification

- Spec: `DW_lza_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=7 | PROVEN | PASS / PASS | 56 / 357.8 um² |
| width=16 | PROVEN | PASS / PASS | 151 / 968.4 um² |
| width=28 | PROVEN | PASS / PASS | 296 / 1818.0 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_lza.v` | `a == b` gives 0 (`c = width - 1` → `c = 0`) | width=16 | caught |

## Example

```verilog
DW_lza #(.width(7)) u0 (.a(a), .b(b), .count(count));
```
