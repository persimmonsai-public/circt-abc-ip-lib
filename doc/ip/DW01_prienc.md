# DW01_prienc — priority encoder (most significant 1)

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_prienc.v` (no internal helpers) |
| ChipWare | [CW_prienc](CW_prienc.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_prienc_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Outputs 1 + the position of the most significant 1 in `A`, or 0 when `A` is zero.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | `8` | input width |
| `INDEX_width` | `4` | output width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | request vector |
| `INDEX` | output | `INDEX_width` | 1 + position of the most significant 1; 0 if `A` = 0 |

## Behaviour

- Encoding: `INDEX` = 1 + position of the most significant 1; 0 when `A` = 0 (library-defined).
- If `INDEX_width` is too small to hold `A_width`, the value is truncated to `INDEX_width` bits (from the RTL assignment); the required relation between the two parameters is not specified.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational loop from bit 0 upward, the last set bit winning; structure left to ABC.

## Verification

- Spec check: `DW01_prienc_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `logic`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, INDEX_width=4 | PROVEN | PASS / PASS | 12 / 53.8 um^2 |
| A_width=32, INDEX_width=6 | PROVEN | PASS / PASS | 57 / 300.3 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_prienc #(.A_width(8), .INDEX_width(4)) u0 (.A(a), .INDEX(index));
```
