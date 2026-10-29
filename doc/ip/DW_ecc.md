# DW_ecc — SECDED error generation, checking and correction

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_ecc.v` |
| ChipWare | [CW_ecc](CW_ecc.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ecc_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Single-error-correcting, double-error-detecting code over `width` data bits with `chkbits` check bits. With `gen = 1` it produces the check bits of `datain`. With `gen = 0` it computes the syndrome of `datain`/`chkin`, flags single and multiple errors, and (unless `correct_n = 1`) corrects a single error on `dataout` or `chkout`. `chkout` carries the syndrome instead of the check bits when `synd_sel = 1`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 32 | data width; must satisfy `width <= 2^(chkbits-1) - chkbits` (public range limit) |
| `chkbits` | 7 | number of check bits |
| `synd_sel` | 0 | with `gen = 0`: 0 = `chkout` is the (corrected) `chkin`, 1 = `chkout` is the syndrome |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `gen` | input | 1 | 1 = generate check bits, 0 = check/correct |
| `correct_n` | input | 1 | active low: enable correction |
| `datain` | input | `width` | data |
| `chkin` | input | `chkbits` | received check bits |
| `err_detect` | output | 1 | an error was detected |
| `err_multpl` | output | 1 | the error is not correctable (multiple error) |
| `dataout` | output | `width` | data, corrected when applicable |
| `chkout` | output | `chkbits` | check bits, corrected check bits, or syndrome |

## Behaviour

- Code (library-defined): extended Hamming. Data bit i sits at Hamming position `pos(i)` = the (i+1)-th integer >= 3 that is not a power of two (3, 5, 6, 7, 9, ...); check bit k < `chkbits-1` covers the positions with bit k set; check bit `chkbits-1` = overall even parity of data and the other check bits. Hsiao codes are also common; not chosen. The real SECDED matrix is likely to differ.
- Syndrome (library-defined): `{total parity of datain and chkin, recomputed check bits ^ chkin[low]}`.
- Flags (library-defined): `err_detect` = syndrome != 0. Correctable = odd parity and the low syndrome is 0 (parity bit), a power of two (check bit) or a data position. `err_multpl` = detected and not correctable (double errors, and odd parity pointing at an unused position).
- Correction (library-defined): `gen = 0`, `correct_n = 0`, correctable: the bad data bit is flipped back on `dataout`, or the bad check bit on `chkout` when `synd_sel = 0`.
- `chkout` (library-defined): `gen = 1` the check bits; `gen = 0` with `synd_sel = 0` the (corrected) `chkin`, with `synd_sel = 1` the syndrome. With `gen = 1` the flags are 0 and `dataout = datain`.
- `width` beyond the range limit: not specified.

## Implementation

- Combinational: XOR trees for the check bits, a syndrome compare against each data position and each check-bit position, and XOR correction gated by `~gen & ~correct_n & correctable`.

## Verification

- Spec: SAT against `DW_ecc_chk` (`tests/spec/code_chk.v`): generated check bits against an independently computed extended Hamming code; for every data word and every single and double error position: no error / every single error corrected (data or check bit, `correct_n` respected) / every double error flagged multiple; syndrome pinned. PROVEN over all inputs, all single and double errors (widths 8, 16, 32, 64).

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=8, chkbits=5, synd_sel=0` | PROVEN | PASS / PASS | 65 / 551.8 um^2 |
| `width=8, chkbits=6, synd_sel=1` | PROVEN | PASS / PASS | 65 / 559.3 um^2 |
| `width=16, chkbits=6, synd_sel=1` | PROVEN | PASS / PASS | 100 / 852.1 um^2 |
| `width=32, chkbits=7, synd_sel=0` | PROVEN | PASS / PASS | 173 / 1652.8 um^2 |
| `width=64, chkbits=8, synd_sel=1` | PROVEN | PASS / PASS | 308 / 2856.5 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_ecc.v`, config `width=8, chkbits=5, synd_sel=0`: "overall parity check leaves out the parity bit" — caught by the spec check (FAIL).

## Example

```verilog
DW_ecc #(.width(32), .chkbits(7), .synd_sel(0))
  u_ecc (.gen(1'b0), .correct_n(1'b0), .datain(d), .chkin(c),
         .err_detect(err), .err_multpl(err_m), .dataout(d_fix), .chkout(c_fix));
```
