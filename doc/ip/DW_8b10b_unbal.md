# DW_8b10b_unbal — 8b/10b unbalanced-character predictor

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_8b10b_unbal.v`, `rtl/dw/cip_8b10b_enc1.v` |
| ChipWare | [CW_8b10b_unbal](CW_8b10b_unbal.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_8b10b_unbal_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Predicts whether a character's 8b/10b code-group (IEEE 802.3 clause 36 code) is unbalanced, i.e. whether sending it flips the running disparity. The answer does not depend on the current disparity. Combinational.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `k28_5_only` | 0 | 1: `k_char = 1` means K28.5 whatever `data_in` is |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `k_char` | input | 1 | 1 = special character |
| `data_in` | input | 8 | character byte (HGFEDCBA, A = bit 0) |
| `unbal` | output | 1 | 1 = the code-group has disparity +-2 |

## Behaviour

- `unbal = 1` when the character's code-group has disparity +-2 (it flips RD); 0 when balanced — library-defined.
- `k_char = 1` with a non-special `data_in`: predicted as the data character (as the encoder sends it) — library-defined.
- `k28_5_only = 1`: `k_char = 1` means K28.5 (`unbal = 1`) whatever `data_in` is — library-defined.

## Implementation

- One `cip_8b10b_enc1` instance with `rd_in = 0`; `unbal` is its `rd_out` (the disparity flips from RD- exactly when the code-group is unbalanced).

## Verification

- Spec: hook `code_fam:unbal8b10b_hook` (`flow/hooks/code_fam.py`; the manifest lists `tests/spec/code_chk.v`, which holds no `DW_8b10b_unbal` checker and is not used by the hook): 802.3 tables self-checked, then exhaustive comparison of all 512 `(k_char, data_in)` inputs against the Python 802.3 encoder. PROVEN.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `k28_5_only=0` | PROVEN | PASS / PASS | 11 / 78.8 um^2 |
| `k28_5_only=1` | PROVEN | PASS / PASS | 14 / 88.8 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `cip_8b10b_enc1.v` (used by this block), planted against `DW_8b10b_enc`: "D.14.7 under RD+ uses P7 instead of A7" — caught by the encoder's spec check (FAIL). No planted bug targets `DW_8b10b_unbal` itself.

## Example

```verilog
DW_8b10b_unbal #(.k28_5_only(0)) u_unbal (.k_char(k), .data_in(d), .unbal(unbal));
```
