# DW01_satrnd — arithmetic saturation and rounding

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_satrnd.v` (no internal helpers) |
| ChipWare | [CW_satrnd](CW_satrnd.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_satrnd_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Selects the field `din[msb_out:lsb_out]`, optionally rounds it using the bit below the field, flags overflow when the (rounded) value does not fit the field, and optionally saturates. `tc` selects two's complement or unsigned interpretation of `din` and the field.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `16` | input width |
| `msb_out` | `15` | most significant bit of the output field |
| `lsb_out` | `0` | least significant bit of the output field |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `din` | input | `width` | input value |
| `tc` | input | 1 | 1 = two's complement, 0 = unsigned |
| `sat` | input | 1 | 1 = clamp on overflow, 0 = wrap |
| `rnd` | input | 1 | 1 = round half up |
| `ov` | output | 1 | rounded value does not fit the field |
| `dout` | output | `msb_out-lsb_out+1` | selected (rounded, saturated) field |

## Behaviour

- Rounding: `rnd` adds `din[lsb_out-1]` (round half up); no effect when `lsb_out` = 0 (library-defined).
- Overflow: `ov` = the rounded value does not fit the field, signed range when `tc` = 1, unsigned when `tc` = 0 (library-defined).
- `sat` = 1: an out-of-range result clamps to the field's max/min; `sat` = 0: it wraps (truncates) (library-defined).
- The RTL header notes that rounding/overflow details are not public.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Field extracted with one extra sign/carry bit, one increment for rounding, range check on the high bits, then a mux to max/min when saturating.

## Verification

- Spec check: `DW01_satrnd_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=16, msb_out=11, lsb_out=4 | PROVEN | PASS / PASS | 36 / 219.0 um^2 |
| width=12, msb_out=7, lsb_out=0 | PROVEN | PASS / PASS | 17 / 108.9 um^2 |
| width=24, msb_out=15, lsb_out=8 | PROVEN | PASS / PASS | 41 / 257.7 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- Spec: `DW01_satrnd` width=16, msb_out=11, lsb_out=4, "rounding disabled" (`(rnd & din[` -> `(1'b0 & din[`) — caught.

## Example

```verilog
DW01_satrnd #(.width(16), .msb_out(11), .lsb_out(4)) u0 (.din(din), .tc(tc), .sat(sat), .rnd(rnd), .ov(ov), .dout(dout));
```
