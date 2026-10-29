# DW01_binenc — binary encoder: position of the least significant 1

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW01_binenc.v` |
| ChipWare | [CW_binenc](CW_binenc.md) (native, adds `ERR`; not a generated wrapper) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_binenc_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
`ADDR` is the bit position of the least significant 1 of `A` (the definition ChipWare's
public table gives for CW_binenc), truncated to ADDR_width bits. `A == 0` gives
`ADDR` = all ones.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 8 | input width |
| `ADDR_width` | 4 | output width |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | input vector |
| `ADDR` | output | `ADDR_width` | position of the least significant 1 |

## Behaviour
- Which 1: the least significant (library-defined; ChipWare's table).
- A = 0: ADDR = all ones (library-defined).
- The position is truncated to ADDR_width bits; if ADDR_width is too narrow for A_width positions, the result wraps (not specified further).

## Implementation
- Combinational `always @*` loop scanning from the MSB down so the lowest set bit is written last.

## Verification
- Spec: `DW01_binenc_chk` in `tests/spec/dp_chk.v`, property check (A = 0 gives all ones; otherwise ADDR < A_width, A[ADDR] = 1 and every bit below it is 0); SAT-proven over all inputs.
- Netlist: SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, ADDR_width=4 | PROVEN | PASS / PASS | 12 / 53.8 um^2 |
| A_width=12, ADDR_width=4 | PROVEN | PASS / PASS | 20 / 97.6 um^2 |
| A_width=32, ADDR_width=6 | PROVEN | PASS / PASS | 58 / 304.0 um^2 |

- Planted bug (`tests/controls.d/dp.yaml`, file `DW01_binenc.v`, A_width=12, ADDR_width=4): "most significant 1 instead of least" (loop direction reversed). Caught in the 2026-10-27 controls run (`results/controls.md`).

## Example
```verilog
DW01_binenc #(.A_width(8), .ADDR_width(4)) u0 (.A(a), .ADDR(addr));
```
