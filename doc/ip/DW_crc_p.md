# DW_crc_p — parallel (combinational) CRC generator/checker

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_crc_p.v` |
| ChipWare | [CW_crc_p](CW_crc_p.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_crc_p_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes the CRC of `data_in` alone, combinationally, for a polynomial of up to 64 bits given by `poly_coef0..3`. A register starting at the initial value absorbs the bits of `data_in` one at a time in the stream order selected by `bit_order`; the result is XORed with the final value and presented on `crc_out` in natural or reflected orientation. `crc_ok` is 1 when `crc_in` equals `crc_out`, i.e. `data_in` plus `crc_in` form a valid record.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 16 | width of `data_in` |
| `poly_size` | 16 | CRC width (degree of the polynomial) |
| `crc_cfg` | 7 | bit 0: initial value; bits 2:1: final XOR (see Behaviour) |
| `bit_order` | 3 | stream order of `data_in` and orientation of `crc_out` (see Behaviour) |
| `poly_coef0` | 4129 | polynomial coefficients 15:0 (4129 = 0x1021, CRC-16-CCITT) |
| `poly_coef1` | 0 | polynomial coefficients 31:16 |
| `poly_coef2` | 0 | polynomial coefficients 47:32 |
| `poly_coef3` | 0 | polynomial coefficients 63:48 |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data_in` | input | `data_width` | data word |
| `crc_in` | input | `poly_size` | CRC to check against |
| `crc_ok` | output | 1 | `crc_in == crc_out` |
| `crc_out` | output | `poly_size` | CRC of `data_in` |

## Behaviour

- Polynomial: `x^poly_size + sum c_i x^i`, `c = {poly_coef3, poly_coef2, poly_coef1, poly_coef0}[poly_size-1:0]` (coefficient 0 in bit 0 of `poly_coef0`) — the usual "normal" catalogue notation; library-defined.
- Algorithm: MSB-first shift register, `fb = R[msb] ^ bit; R = (R << 1) ^ (fb ? poly : 0)`, one data bit per step; then `C = R ^ XOROUT` — library-defined.
- `crc_cfg[0]`: initial value, 0 = all zeros, 1 = all ones — library-defined.
- `crc_cfg[2:1]`: final XOR, 0 none, 1 all ones, 2 `...0101`, 3 `...1010` (in coefficient order) — library-defined.
- `bit_order` (library-defined):
  - 0: `data_in[msb]` first, CRC natural;
  - 1: `data_in[0]` first, CRC reflected;
  - 2: bytes from the most significant, each LSB first, reflected;
  - 3: bytes from the least significant, each MSB first, natural.
  - "Byte" = 8 bits when `data_width % 8 == 0`, else the whole word (so 2 acts as 1 and 3 as 0).
- Catalogue mapping: `bit_order` 1 (little-endian byte packing) and 2 (big-endian packing) give the catalogue's refin=refout=true CRCs; 0 (big-endian) and 3 (little-endian) give refin=refout=false.
- `crc_out` orientation: natural `crc_out[i]` = coefficient i; reflected `crc_out[i]` = coefficient `poly_size-1-i`.
- `crc_ok = (crc_in == crc_out)` — library-defined.
- The real vendor `crc_cfg` / `bit_order` encodings are likely to differ (family page, "Not implemented").

## Implementation

- Purely combinational: the bit-serial update unrolled `data_width` times (one generate stage per stream position), followed by the constant XOR and a fixed bit permutation for the orientation.
- No pipelining; circt-abc and ABC optimise the XOR network.

## Verification

- Spec: SAT against the bit-serial checker `DW_crc_p_chk` (`tests/spec/code_chk.v`), plus hook `code_fam:crc_p` (`flow/hooks/code_fam.py`): 500 random vectors from the Python model plus the all-zeros and all-ones words, and the catalogue check value of "123456789" for every catalogued configuration (where the string fits one data word, as in all the 72-bit configurations). The Python model is two independent models (bit-serial library semantics, and a byte-wise catalogue model) that reproduce the published catalogue check values.
- PROVEN means SAT over all inputs (all 11 configurations, up to 72-bit data and CRC-32).

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `data_width=8, poly_size=8, crc_cfg=0, bit_order=0, poly_coef0=7` | PROVEN | PASS / PASS | 27 / 300.3 um^2 |
| `data_width=16, poly_size=16, crc_cfg=7, bit_order=3, poly_coef0=4129` | PROVEN | PASS / PASS | 73 / 660.6 um^2 |
| `data_width=12, poly_size=5, crc_cfg=5, bit_order=2, poly_coef0=5` | PROVEN | PASS / PASS | 23 / 296.5 um^2 |
| `data_width=32, poly_size=16, crc_cfg=2, bit_order=1, poly_coef0=32773` | PROVEN | PASS / PASS | 89 / 802.0 um^2 |
| `data_width=72, poly_size=32, crc_cfg=3, bit_order=1, poly_coef0=7607, poly_coef1=1217` | PROVEN | PASS / PASS | 568 / 7030.5 um^2 |
| `data_width=72, poly_size=32, crc_cfg=3, bit_order=2, poly_coef0=7607, poly_coef1=1217` | PROVEN | PASS / PASS | 574 / 7055.5 um^2 |
| `data_width=72, poly_size=32, crc_cfg=3, bit_order=0, poly_coef0=7607, poly_coef1=1217` | PROVEN | PASS / PASS | 559 / 7064.3 um^2 |
| `data_width=72, poly_size=16, crc_cfg=1, bit_order=0, poly_coef0=4129` | PROVEN | PASS / PASS | 218 / 2867.8 um^2 |
| `data_width=72, poly_size=16, crc_cfg=0, bit_order=3, poly_coef0=4129` | PROVEN | PASS / PASS | 215 / 3049.2 um^2 |
| `data_width=72, poly_size=16, crc_cfg=0, bit_order=1, poly_coef0=32773` | PROVEN | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 156 / 1985.7 um^2 |
| `data_width=72, poly_size=8, crc_cfg=0, bit_order=0, poly_coef0=7` | PROVEN | PASS / PASS | 153 / 2177.1 um^2 |

The two `TIMEOUT/SIM_PASS` netlist results (72x16 CRC-16/ARC) hit the 300 s SAT budget and fall back to gate-level simulation. Manifest comments name the catalogued configurations: CRC-32/ISO-HDLC (`bit_order` 1 and 2), CRC-32/BZIP2, CRC-16/IBM-3740, CRC-16/XMODEM, CRC-16/ARC, CRC-8/SMBUS.

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_crc_p.v`, config `data_width=32, poly_size=16, crc_cfg=2, bit_order=1, poly_coef0=32773`: "bit_order 1 streams the word msb first" — caught by the spec check (FAIL).

## Example

```verilog
// CRC-16-CCITT over a 16-bit word (defaults)
DW_crc_p #(.data_width(16), .poly_size(16), .crc_cfg(7), .bit_order(3),
           .poly_coef0(4129), .poly_coef1(0), .poly_coef2(0), .poly_coef3(0))
  u_crc (.data_in(data), .crc_in(crc_rx), .crc_ok(ok), .crc_out(crc));
```
