# CW_binenc — binary encoder with error flag

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_binenc.v`, `rtl/dw/DW01_binenc.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_binenc.scala`; native because `DW01_binenc_inst.v` has no `ERR` output (family page) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z` is the position of the least significant 1 of `A` (as DW01_binenc) and `ERR = (A == 0)`.
ChipWare's part has the `ERR` output that DW01_binenc lacks, so it is implemented natively
over DW01_binenc rather than generated as a wrapper.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `wA` | 2 | input width |
| `wZ` | 1 | output width |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `wA` | input vector |
| `Z` | output | `wZ` | position of the least significant 1 |
| `ERR` | output | 1 | 1 when A = 0 |

## Behaviour
- Which 1: the least significant (library-defined; ChipWare's table).
- A = 0: Z = all ones and ERR = 1 (library-defined).
- The position is truncated to wZ bits (as DW01_binenc).

## Implementation
- `DW01_binenc #(wA, wZ)` plus a NOR reduction for ERR.

## Verification
- Spec: `CW_binenc_chk` in `tests/spec/dp_chk.v` (same property as DW01_binenc plus `ERR == (A == 0)`), SAT-proven over all inputs.
- Netlist: SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wZ=3 | PROVEN | PASS / PASS | 12 / 63.8 um^2 |
| wA=12, wZ=4 | PROVEN | PASS / PASS | 23 / 122.6 um^2 |

- Planted bugs: none target `cw/CW_binenc.v`; the DW01_binenc control ("most significant 1 instead of least") mutates `DW01_binenc.v`, which this block instantiates, but is run against DW01_binenc.

## Example
```verilog
CW_binenc #(.wA(8), .wZ(3)) u0 (.A(a), .Z(z), .ERR(err));
```
