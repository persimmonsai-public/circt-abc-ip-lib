# DW_squarep — partial-product squarer

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_squarep.v` plus `rtl/dw/DW02_multp.v` |
| ChipWare | [CW_squarep](CW_squarep.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_squarep_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Squares `a` and returns the result in carry-save form: `out0 + out1 == a * a`
mod 2^(2*width), two's complement when `tc = 1`. The split between `out0` and
`out1` is implementation defined; only their sum is specified and checked.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | width of `a` |
| `verif_en` | 2 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | operand |
| `tc` | input | 1 | 1 = two's complement |
| `out0` | output | `2*width` | partial product 0 |
| `out1` | output | `2*width` | partial product 1 |

## Behaviour

- `out0 + out1 == a²` mod 2^(2*width); the split is library-defined (carry-save), and only the sum is specified and checked.
- `verif_en`: accepted and ignored.

## Implementation

- `DW02_multp` with both operands = `a` and `out_width = 2*width` (carry-save reduction of the partial products).

## Verification

- Spec: `DW_squarep_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.
- The `sim_only` 12-bit configuration is spec-checked by simulation and gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=5 | PROVEN | PASS / PASS | 97 / 630.6 um² |
| width=8 | PROVEN | PASS / PASS | 282 / 1899.3 um² |
| width=12 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 686 / 4743.3 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_squarep.v` or `DW02_multp.v`.

## Example

```verilog
DW_squarep #(.width(8), .verif_en(2))
  u0 (.a(a), .tc(tc), .out0(out0), .out1(out1));
```
