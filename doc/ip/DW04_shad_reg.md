# DW04_shad_reg — system register with optional scannable shadow register

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW04_shad_reg.v` |
| ChipWare | [CW_shad_reg](CW_shad_reg.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW04_shad_reg_inst.v |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function
`sys_out` is `datain` registered on the rising edge of `sys_clk`. With bld_shad_reg = 1
a shadow register on `shad_clk` either captures `sys_out` (SE = 0) or shifts toward the MSB
taking SI into bit 0 (SE = 1); SO is its MSB. With bld_shad_reg = 0 there is no shadow
register. Reset is asynchronous, active low, and clears both registers.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | register width |
| `bld_shad_reg` | 1 | 1 = build the shadow register, 0 = none |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `datain` | input | `width` | system register input |
| `sys_clk` | input | 1 | system register clock, rising edge |
| `shad_clk` | input | 1 | shadow register clock, rising edge |
| `reset` | input | 1 | asynchronous reset, active low |
| `SI` | input | 1 | scan input, enters shadow bit 0 |
| `SE` | input | 1 | 1 = scan shift, 0 = capture sys_out |
| `sys_out` | output | `width` | system register |
| `shad_out` | output | `width` | shadow register (0 when bld_shad_reg = 0) |
| `SO` | output | 1 | scan output: shadow MSB |

## Behaviour
- On shad_clk: SE = 0 captures sys_out; SE = 1 shifts toward the MSB taking SI into bit 0 (library-defined).
- SO = shadow MSB in both modes (the ChipWare table: "MSB first") (library-defined).
- Reset: asynchronous active low, clears both registers (the ChipWare table gives "asynchronous active low") (library-defined).
- bld_shad_reg = 0: no shadow register; shad_out = 0, SO = 0 (library-defined).
- Default bld_shad_reg differs: the DW template uses 1, ChipWare (CW_shad_reg) uses 0 (family page).
- Relationship between sys_clk and shad_clk: not specified (two independent clocks).

## Implementation
- Two flop banks: `sys_q` on sys_clk and, under `generate` when bld_shad_reg != 0, `shad_q` on shad_clk; both with asynchronous active-low reset.

## Verification
- Spec: `DW04_shad_reg_ref` in `tests/spec/dp_ref.v` (bit-by-bit shift loop), generic two-clock testbench (sys_clk and shad_clk at 10 and 14 ns periods; manifest `clocks: {sys_clk: 5, shad_clk: 7}`, `bias: {SE: 0.5}`).
- Not yet through `flow/regress.py` or `flow/controls.py` (family page, "Added since that run").

Manifest configurations (`tests/manifest.d/dp.yaml`), not yet regressed:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, bld_shad_reg=1 | not yet regressed | not yet regressed | — |
| width=1, bld_shad_reg=1 | not yet regressed | not yet regressed | — |
| width=13, bld_shad_reg=0 | not yet regressed | not yet regressed | — |

- Planted bug (`tests/controls.d/dp.yaml`, file `DW04_shad_reg.v`, width=8, bld_shad_reg=1): "scan shifts toward the LSB". Not yet run.

## Example
```verilog
DW04_shad_reg #(.width(8), .bld_shad_reg(1)) u0 (
  .datain(d), .sys_clk(sys_clk), .shad_clk(shad_clk), .reset(rst_n),
  .SI(si), .SE(se), .sys_out(sys_out), .shad_out(shad_out), .SO(so));
```
