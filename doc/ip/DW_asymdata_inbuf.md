# DW_asymdata_inbuf — asymmetric FIFO input buffer (packs narrow pushes into one word)

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymdata_inbuf.v` |
| ChipWare | [CW_asymdata_inbuf](CW_asymdata_inbuf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymdata_inbuf_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

The packing stage of an asymmetric FIFO on its own: K = `out_width / in_width`
narrow pushes are collected into one `out_width`-bit word, which is offered to
the FIFO with `push_wd_n = 0`. K - 1 partial-word registers stage the
subwords; the K-th push (or a flush) assembles the word combinationally on
`data_out`. `out_width` must be a multiple of `in_width`; equal widths pass
words straight through.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `in_width` | 8 | width of a pushed subword (`data_in`) |
| `out_width` | 16 | width of the assembled word (`data_out`); a multiple of `in_width` |
| `err_mode` | 0 | accepted and ignored (the ChipWare table calls it a placeholder) |
| `byte_order` | 0 | 0: first subword in the most significant bits; 1: in the least significant bits |
| `flush_value` | 0 | fill of a flushed word's unfilled subwords: 0 = zeros, 1 = all ones |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_push` | input | 1 | clock |
| `rst_push_n` | input | 1 | asynchronous reset, active low; empties the buffer |
| `init_push_n` | input | 1 | synchronous reset, active low; empties the buffer |
| `push_req_n` | input | 1 | push request, active low |
| `data_in` | input | `in_width` | subword to push |
| `flush_n` | input | 1 | flush request, active low: push the partial word |
| `fifo_full` | input | 1 | full flag of the downstream FIFO |
| `push_wd_n` | output | 1 | word push to the FIFO, active low (combinational) |
| `data_out` | output | `out_width` | assembled word; undefined while `push_wd_n = 1` |
| `inbuf_full` | output | 1 | K-1 subwords staged |
| `part_wd` | output | 1 | at least one subword staged |
| `push_error` | output | 1 | sticky error: a word was offered while `fifo_full = 1` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- The K-th push or a flush offers the word: `push_wd_n = 0` and `data_out` (combinational). `data_out` is undefined otherwise.
- `flush_n = 0` with at least one subword staged pushes the partial word. Its unfilled subwords are 0 (`flush_value = 0`) or all ones (`flush_value = 1`). A push in the same cycle becomes the first subword of the next word. A flush with nothing staged does nothing.
- `byte_order` 0 puts the first subword in the most significant bits; 1 in the least significant bits.
- `inbuf_full` = K-1 subwords staged (0 when K = 1); `part_wd` = at least one subword staged.
- The buffer does not wait for the FIFO: a word offered while `fifo_full = 1` is still offered and sets `push_error`.
- `push_error` is registered and held until `rst_push_n` / `init_push_n`.
- `rst_push_n` is asynchronous, `init_push_n` synchronous; both active low, both empty the buffer and clear the error.
- `err_mode` is accepted and ignored.

## Implementation

- A subword counter `sub` and an `out_width`-bit staging register holding staged subwords at their final positions (unfilled positions 0).
- `data_out` is the staging register ORed with `data_in` at position `sub` (or with the flush fill), so the word is available in the cycle of the K-th push.
- Single clock domain (`clk_push`); no internal helpers instantiated.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) compares the block cycle by cycle with `DW_asymdata_inbuf_ref` in `tests/spec/mem_ref.v` in random simulation. `data_out` is a don't-care while `push_wd_n` is high. Coverage (`x_cover`): `push_wd_n`, `push_error`, and `inbuf_full`/`part_wd` where `out_width > in_width`.
- Manifest configurations (`tests/manifest.d/mem.yaml`), pack ratios 1, 2, 3 and 4, both `byte_order`s, both `flush_value`s:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| in_width=8, out_width=16, err_mode=0, byte_order=0, flush_value=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 60 / 744.5 um² |
| in_width=4, out_width=16, err_mode=0, byte_order=1, flush_value=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 84 / 878.3 um² |
| in_width=3, out_width=9, err_mode=0, byte_order=0, flush_value=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 49 / 561.8 um² |
| in_width=5, out_width=5, err_mode=0, byte_order=0, flush_value=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 4 / 38.8 um² |

- Planted bugs (`tests/controls.d/mem.yaml`): "flush_value ignored (flushed subwords always 0)" in `DW_asymdata_inbuf.v`, run on in_width=4, out_width=16, byte_order=1, flush_value=1. Not yet run through `flow/controls.py`.

## Example

```verilog
DW_asymdata_inbuf #(.in_width(8), .out_width(16), .err_mode(0), .byte_order(0),
                    .flush_value(0)) u0 (
  .clk_push(clk), .rst_push_n(rst_n), .init_push_n(1'b1),
  .push_req_n(push_req_n), .data_in(data_in), .flush_n(flush_n),
  .fifo_full(fifo_full), .push_wd_n(push_wd_n), .data_out(word),
  .inbuf_full(inbuf_full), .part_wd(part_wd), .push_error(push_error));
```
