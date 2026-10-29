# DW_8b10b_enc — 8b/10b encoder, 1-16 bytes per clock

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_8b10b_enc.v`, `rtl/dw/cip_8b10b_enc1.v` |
| ChipWare | [CW_8b10b_enc](CW_8b10b_enc.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_8b10b_enc_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Encodes `bytes` bytes per clock into 8b/10b code-groups (IEEE 802.3 clause 36 code). The most significant byte is encoded first with the current running disparity and each later lane continues from the previous lane's disparity. The code-groups and the new running disparity are registered.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `bytes` | 2 | bytes per clock (1 to 16) |
| `k28_5_only` | 0 | 1: `k_char = 1` always sends K28.5 |
| `en_mode` | 1 | 0: `enable` ignored; 1: registers update only when `enable = 1` |
| `init_mode` | 1 | effect of `init_rd_n` (see Behaviour) |
| `rst_mode` | 0 | 0: asynchronous `rst_n`; 1: synchronous |
| `op_iso_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (async or sync per `rst_mode`) |
| `init_rd_n` | input | 1 | synchronous, active low: initialise the running disparity |
| `init_rd_val` | input | 1 | running disparity to initialise to (0 = RD-, 1 = RD+) |
| `k_char` | input | `bytes` | per lane: 1 = special character |
| `data_in` | input | `bytes*8` | bytes to encode |
| `rd` | output | 1 | running disparity the next data will be encoded with |
| `data_out` | output | `bytes*10` | code-groups of the last data encoded |
| `enable` | input | 1 | update enable (when `en_mode = 1`) |

## Behaviour

- Code: IEEE 802.3 clause 36 (5b/6b, 3b/4b, D.x.A7 rule, the 12 special code-groups, the 36.2.4.4 running-disparity rules).
- Bit placement (library-defined): `data_in` byte = HGFEDCBA, A = bit 0. Code-group `abcdei fghj` with `a` in the MSB of its 10-bit field.
- Lanes (library-defined): the most significant byte / 10-bit field is first in time; the disparity chains from it to the least significant.
- `rd` encoding (library-defined): 0 = RD-, 1 = RD+. Reset value RD-.
- `en_mode` (library-defined): 0: `enable` ignored; 1: registers update only when `enable = 1`.
- `rst_mode` (library-defined): 0 asynchronous, 1 synchronous `rst_n`; reset clears every register.
- `op_iso_mode`: accepted and ignored.
- Encoder timing (library-defined): `data_out` and `rd` are registers; `rd` is the disparity the next data will be encoded with. Reset: `rd = 0` (RD-), `data_out = 0`.
- `init_mode` (library-defined), `init_rd_n = 0` (sync, when enabled): mode 0 sets `rd = init_rd_val` and nothing is encoded that cycle (`data_out` holds); mode 1 encodes this cycle's data starting from `init_rd_val`.
- `k_char = 1` with a non-special byte: encoded as the data character — library-defined.
- `k28_5_only = 1`: `k_char = 1` always sends K28.5, whatever `data_in` is — library-defined.

## Implementation

- `bytes` instances of the one-byte encoder `cip_8b10b_enc1` (lookup of the 5b/6b and 3b/4b sub-blocks) chained through the running disparity, followed by the `data_out` and `rd` registers.

## Verification

- Spec: hook `code_fam:enc8b10b_hook` (`flow/hooks/code_fam.py`). The manifest lists `tests/spec/code_ref.v`, but it holds no 8b/10b model: the hook writes its own reference `DW_8b10b_enc_ref` (`enc_ref.v` in the job's run directory). Checks: Python 802.3 tables (self-checked: disparity in {0, +-2}, run length <= 5 within and across code-groups, comma only in K28.1/.5/.7, one-to-one) turned into a Verilog lookup reference; 20,000-cycle random comparison; exhaustive enumeration; 20,000-cycle encoder-to-decoder round trip.
- PROVEN for `bytes <= 2`: both disparities x every `(k_char, data_in)` combination, compared after both the disparity-setting and the encoding cycle; `bytes = 4` is SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `bytes=1, k28_5_only=0, en_mode=1, init_mode=1, rst_mode=0, op_iso_mode=0` | PROVEN | PASS / PASS | 95 / 863.3 um^2 |
| `bytes=2, k28_5_only=0, en_mode=0, init_mode=0, rst_mode=1, op_iso_mode=0` | PROVEN | PASS / PASS | 183 / 1517.7 um^2 |
| `bytes=1, k28_5_only=1, en_mode=1, init_mode=0, rst_mode=0, op_iso_mode=0` | PROVEN | PASS / PASS | 94 / 858.3 um^2 |
| `bytes=4, k28_5_only=0, en_mode=1, init_mode=1, rst_mode=0, op_iso_mode=0` | SIM_PASS | PASS / PASS | 389 / 3444.6 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `cip_8b10b_enc1.v`, config `bytes=1, k28_5_only=0, en_mode=1, init_mode=1, rst_mode=0, op_iso_mode=0`: "D.14.7 under RD+ uses P7 instead of A7" — caught by the spec check (FAIL).

## Example

```verilog
DW_8b10b_enc #(.bytes(2), .k28_5_only(0), .en_mode(1), .init_mode(1),
               .rst_mode(0), .op_iso_mode(0))
  u_enc (.clk(clk), .rst_n(rst_n), .init_rd_n(init_rd_n), .init_rd_val(1'b0),
         .k_char(k), .data_in(d), .rd(rd), .data_out(cg), .enable(en));
```
