# DW01_mux_any — universal multiplexer

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_mux_any.v` (no internal helpers) |
| ChipWare | [CW_mux_any](CW_mux_any.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_mux_any_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Treats `A` as a packed array of `MUX_width`-bit words and outputs word `SEL`: `MUX = A[SEL*MUX_width +: MUX_width]`. Bits of the selected word that lie beyond `A_width` (a partial last word, or `SEL` past the end) read as 0.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | `8` | width of the packed input |
| `SEL_width` | `2` | select width |
| `MUX_width` | `2` | output (word) width |
| `bal_str` | `0` | balanced-structure hint; accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | packed input words |
| `SEL` | input | `SEL_width` | word index |
| `MUX` | output | `MUX_width` | selected word |

## Behaviour

- Select past the end: reads 0, also for the bits of a partial last word (library-defined).
- `bal_str` is accepted and ignored.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- `A` zero-padded to a whole number of words, then a compare-and-select loop over the words; structure left to ABC.

## Verification

- Spec check: `DW01_mux_any_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `logic`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SEL_width=2, MUX_width=2 | PROVEN | PASS / PASS | 3 / 45.0 um^2 |
| A_width=10, SEL_width=3, MUX_width=3 | PROVEN | PASS / PASS | 11 / 88.8 um^2 |
| A_width=64, SEL_width=3, MUX_width=8 | PROVEN | PASS / PASS | 48 / 346.6 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_mux_any #(.A_width(8), .SEL_width(2), .MUX_width(2)) u0 (.A(a), .SEL(sel), .MUX(mux));
```
