# DW_mult_dx — duplex multiplier

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_mult_dx.v` plus `rtl/dw/DW02_mult.v` |
| ChipWare | [CW_mult_dx](CW_mult_dx.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_mult_dx_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Multiplies `a` by `b` either as one `width` x `width` product (simplex,
`dplx = 0`) or as two independent products of the low `p1_width` bits and of
the remaining high bits (duplex, `dplx = 1`). Operands are two's complement
when `tc = 1`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 16 | operand width |
| `p1_width` | 8 | width of part 1 (low bits) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | multiplicand |
| `b` | input | `width` | multiplier |
| `tc` | input | 1 | 1 = two's complement |
| `dplx` | input | 1 | 1 = duplex (two products), 0 = simplex |
| `product` | output | `2*width` | product(s) |

## Behaviour

- `dplx = 0`: `product = a * b` (width x width).
- `dplx = 1`: `product[2*p1_width-1:0] = a[p1_width-1:0] * b[p1_width-1:0]` and `product[2*width-1:2*p1_width] = a[width-1:p1_width] * b[width-1:p1_width]`.
- Duplex placement `{a_hi·b_hi, a_lo·b_lo}` (part 1 in the low 2·p1_width bits) is library-defined.

## Implementation

- One full-width and two part `DW02_mult` instances, selected by `dplx`. Correct but larger than a shared-array design (family page).

## Verification

- Spec: `DW_mult_dx_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.
- The 10-bit configuration is not under `sim_only`, but both of its SAT checks timed out in the 2026-10-27 run: the spec proof (`results/spec/DW_mult_dx/width10_p1_width4/spec_sat.log`: "proof did time out") fell back to 4,000 random vectors (SIM_PASS), and netlist equivalence (TIMEOUT) to gate-level simulation. So no configuration above 8 bits is SAT-proven. The `sim_only` 16-bit configuration is simulation only (spec and gate level).

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, p1_width=4 | PROVEN | PASS / PASS | 570 / 4055.1 um² |
| width=10, p1_width=4 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 1004 / 7090.6 um² |
| width=16, p1_width=8 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2670 / 18789.3 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_mult_dx.v` or `DW02_mult.v`.

## Example

```verilog
DW_mult_dx #(.width(16), .p1_width(8))
  u0 (.a(a), .b(b), .tc(tc), .dplx(dplx), .product(product));
```
