# DW_gray_sync — counter carried across clock domains as a Gray code

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_gray_sync.v`, `rtl/dw/DW_sync.v` |
| ChipWare | [CW_gray_sync](CW_gray_sync.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_gray_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
A binary counter in `clk_s` whose value is carried to `clk_d` as a Gray code.
`count_s` advances on `en_s`; `offset_count_s` is the count plus `offset`.
The encoded count crosses through optional `clk_s` pipeline flops and a
`DW_sync`, and `count_d` is the synchronized code converted back to a count
on `count_s`'s scale.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |
| `offset` | 0 | Gray-window offset; the count wraps after 2^`width` - 2·`offset` values |
| `reg_count_d` | 1 | 1: `count_d` through one more `clk_d` flop; 0: direct from the decoder |
| `f_sync_type` | 2 | `DW_sync` type |
| `tst_mode` | 0 | passed to `DW_sync` |
| `verif_en` | 2 | accepted and ignored |
| `pipe_delay` | 0 | 0..2 extra `clk_s` flops before the crossing (values above 2 act as 2) |
| `reg_count_s` | 1 | 1: `count_s` is the registered count; 0: the count after this cycle's `en_s` |
| `reg_offset_count_s` | 1 | as `reg_count_s`, for `offset_count_s` |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous clear, active low |
| `en_s` | input | 1 | count enable |
| `count_s` | output | `width` | source count |
| `offset_count_s` | output | `width` | count + `offset` (mod 2^`width`): the registered count, or with `reg_offset_count_s = 0` the count after this cycle's `en_s` |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous clear, active low |
| `count_d` | output | `width` | synchronized count |
| `test` | input | 1 | scan select, to `DW_sync` |

## Behaviour
- `count_s` advances on `en_s` and wraps from 2^`width` - 2·`offset` - 1 to 0, i.e. after 2^`width` - 2·`offset` values (library-defined).
- The crossing carries `gray(count + offset) ^ gray(offset)`: the window [`offset`, 2^`width` - `offset`) of the reflected Gray code is cyclic, so every step, the wrap included, changes one bit; the XOR makes the reset value 0 (library-defined; checked by script for every width 1..7 and offset).
- `reg_count_s` / `reg_offset_count_s = 0` show the value after this cycle's `en_s` (combinational) (library-defined).
- `pipe_delay` adds 0..2 `clk_s` flops before the crossing; `reg_count_d 1` adds one `clk_d` flop after the decoder (library-defined).
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain. `verif_en` ignored. Zero-delay simulation: metastability not modelled.

## Implementation
- Source: count register and Gray-code register of the next count, optional pipeline shift register; `DW_sync` (`width` bits) into `clk_d`; destination: XOR with `gray(offset)`, Gray-to-binary decode, offset subtraction, optional output flop.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_gray_sync_ref` in `tests/spec/mem_ref.v` (binary values through delay lines), 20,000 steps per variant; variants with `clk_s`/`clk_d` half periods 5/7 ns and 7/3 ns; random resets; data compared every step.
- Netlist: synthesis on SKY130 HD and Nangate45 plus formal check (`PASS`) or 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, offset=0, reg_count_d=1, f_sync_type=2, tst_mode=0, verif_en=2, pipe_delay=0, reg_count_s=1, reg_offset_count_s=1 | SIM_PASS | PASS / PASS | 110 / 1487.7 um^2 |
| width=6, offset=5, reg_count_d=0, f_sync_type=3, tst_mode=1, verif_en=2, pipe_delay=2, reg_count_s=0, reg_offset_count_s=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 162 / 1870.5 um^2 |
| width=4, offset=3, reg_count_d=1, f_sync_type=1, tst_mode=0, verif_en=2, pipe_delay=1, reg_count_s=1, reg_offset_count_s=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 73 / 912.1 um^2 |

- Planted bugs: in `DW_gray_sync.v`, the counter wraps at the wrong value when `offset > 0` (`{width{1'b1}} - OFS` instead of `- 2 * OFS`), config width=6, offset=5; caught by the spec check (`results/controls.md`). The `DW_sync.v` control targets a file this block uses but is run on `DW_sync` only.

## Example
```verilog
DW_gray_sync #(.width(8), .offset(0), .reg_count_d(1), .f_sync_type(2), .tst_mode(0),
               .verif_en(2), .pipe_delay(0), .reg_count_s(1), .reg_offset_count_s(1)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(init_s_n), .en_s(en_s),
  .count_s(count_s), .offset_count_s(offset_count_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n),
  .count_d(count_d), .test(1'b0));
```
