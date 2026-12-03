# DW_asymdata_outbuf — asymmetric FIFO output buffer (unpacks one word into narrow pops)

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymdata_outbuf.v` |
| ChipWare | [CW_asymdata_outbuf](CW_asymdata_outbuf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymdata_outbuf_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

The unpacking stage of an asymmetric FIFO on its own: the FIFO's oldest word
(`data_in`, `in_width` bits) is handed out as K = `in_width / out_width`
subwords. `data_out` is the current subword; each pop advances one subword,
and the K-th pop also pops the FIFO word (`pop_wd_n = 0`). `in_width` must be
a multiple of `out_width`; equal widths pass words straight through.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `in_width` | 16 | width of the FIFO word (`data_in`); a multiple of `out_width` |
| `out_width` | 8 | width of a popped subword (`data_out`) |
| `err_mode` | 0 | accepted and ignored (the ChipWare table calls it a placeholder) |
| `byte_order` | 0 | 0: the first subword is the most significant one; 1: the least significant |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_pop` | input | 1 | clock |
| `rst_pop_n` | input | 1 | asynchronous reset, active low |
| `init_pop_n` | input | 1 | synchronous reset, active low |
| `pop_req_n` | input | 1 | subword pop request, active low |
| `data_in` | input | `in_width` | the FIFO's oldest word |
| `fifo_empty` | input | 1 | empty flag of the upstream FIFO |
| `pop_wd_n` | output | 1 | word pop to the FIFO, active low (combinational) |
| `data_out` | output | `out_width` | current subword of `data_in` |
| `part_wd` | output | 1 | some subwords of the current word already popped |
| `pop_error` | output | 1 | sticky error: pop while `fifo_empty = 1` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `data_out` is the current subword of `data_in` (combinational from `data_in` and the subword counter).
- A pop (`pop_req_n = 0`) while `fifo_empty = 0` advances one subword; the K-th pop pops the FIFO word: `pop_wd_n = 0`, combinational.
- A pop while `fifo_empty = 1` is ignored and sets `pop_error`.
- `byte_order` 0: the first subword is the most significant; 1: the least significant.
- `part_wd` = at least one subword of the current word already popped.
- `pop_error` is registered and held until `rst_pop_n` / `init_pop_n`.
- `rst_pop_n` is asynchronous, `init_pop_n` synchronous; both active low, both empty the buffer.
- `err_mode` is accepted and ignored.

## Implementation

- A subword counter `sub` (clog2 K bits); no data register: `data_out` is selected from `data_in` by an OR of masked candidates.
- Single clock domain (`clk_pop`); no internal helpers instantiated.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) compares the block cycle by cycle with `DW_asymdata_outbuf_ref` in `tests/spec/mem_ref.v` in random simulation. Coverage (`x_cover`): `pop_wd_n`, `pop_error`, and `part_wd` where `in_width > out_width`.
- Manifest configurations (`tests/manifest.d/mem.yaml`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| in_width=16, out_width=8, err_mode=0, byte_order=0 | SIM_PASS | PASS / PASS | 16 / 176.4 um² |
| in_width=16, out_width=4, err_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 16 / 230.2 um² |
| in_width=9, out_width=3, err_mode=0, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 21 / 202.7 um² |
| in_width=6, out_width=6, err_mode=0, byte_order=1 | SIM_PASS | PASS / PASS | 5 / 45.0 um² |

- Planted bugs (`tests/controls.d/mem.yaml`): "byte_order ignored (always MSB first)" in `DW_asymdata_outbuf.v`, run on in_width=16, out_width=4, byte_order=1. Not yet run through `flow/controls.py`.

## Example

```verilog
DW_asymdata_outbuf #(.in_width(16), .out_width(8), .err_mode(0), .byte_order(0)) u0 (
  .clk_pop(clk), .rst_pop_n(rst_n), .init_pop_n(1'b1),
  .pop_req_n(pop_req_n), .data_in(fifo_word), .fifo_empty(fifo_empty),
  .pop_wd_n(pop_wd_n), .data_out(data_out), .part_wd(part_wd),
  .pop_error(pop_error));
```
