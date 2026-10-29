# DW_8b10b_dec — 8b/10b decoder with code and disparity errors

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_8b10b_dec.v`, `rtl/dw/cip_8b10b_dec1.v`, `rtl/dw/cip_8b10b_enc1.v` |
| ChipWare | [CW_8b10b_dec](CW_8b10b_dec.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_8b10b_dec_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Decodes `bytes` 8b/10b code-groups per clock (IEEE 802.3 clause 36 code) into bytes and special-character flags, and classifies each code-group as valid, running-disparity error or code error. The most significant 10-bit field is decoded first with the current running disparity; each later lane continues from the previous lane's disparity. All outputs are registered.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `bytes` | 2 | code-groups per clock (1 to 16) |
| `k28_5_only` | 0 | 1: K28.5 is the only valid special code-group |
| `en_mode` | 0 | 0: `enable` ignored; 1: registers update only when `enable = 1` |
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
| `data_in` | input | `bytes*10` | code-groups |
| `error` | output | 1 | `rd_err | code_err` |
| `rd` | output | 1 | running disparity after the last decoded code-groups |
| `k_char` | output | `bytes` | per lane: special character decoded |
| `data_out` | output | `bytes*8` | decoded bytes |
| `rd_err` | output | 1 | OR of `rd_err_bus` |
| `code_err` | output | 1 | OR of `code_err_bus` |
| `enable` | input | 1 | update enable (when `en_mode = 1`) |
| `rd_err_bus` | output | `bytes` | per lane running-disparity error (bit `bytes-1` = first lane) |
| `code_err_bus` | output | `bytes` | per lane code error (bit `bytes-1` = first lane) |

## Behaviour

- Code: IEEE 802.3 clause 36 (5b/6b, 3b/4b, D.x.A7 rule, the 12 special code-groups, the 36.2.4.4 running-disparity rules).
- Bit placement (library-defined): decoded byte (`data_out` lane) = HGFEDCBA, A = bit 0. Code-group `abcdei fghj` with `a` in the MSB of its 10-bit field of `data_in`.
- Lanes (library-defined): the most significant byte / 10-bit field is first in time; the disparity chains from it to the least significant.
- `rd` encoding (library-defined): 0 = RD-, 1 = RD+. Reset value RD-.
- `en_mode` (library-defined): 0: `enable` ignored; 1: registers update only when `enable = 1`.
- `rst_mode` (library-defined): 0 asynchronous, 1 synchronous `rst_n`; reset clears every register.
- `op_iso_mode`: accepted and ignored.
- Decoder timing (library-defined): every output registered; `rd` = disparity after the last decoded code-groups.
- `init_mode` (library-defined), `init_rd_n = 0` (sync, when enabled): mode 0 sets `rd = init_rd_val` and the other registers hold; mode 1 decodes this cycle's data starting from `init_rd_val`.
- Errors (library-defined): code error = valid in neither disparity column; RD error = valid only in the other column. A code-error byte decodes as 0x00 with `k_char = 0`. `rd` follows the 802.3 sub-block rules on the received bits even after an error.
- `k28_5_only = 1`: only K28.5 is a valid special code-group; the other 11 are code errors — library-defined.

## Implementation

- `bytes` instances of `cip_8b10b_dec1` chained through the running disparity. Each decodes the sub-blocks to a candidate (byte, k) and re-encodes it with two `cip_8b10b_enc1` instances (current and opposite disparity) to classify errors.
- Output registers for `rd`, `data_out`, `k_char`, `rd_err_bus`, `code_err_bus`; `rd_err`, `code_err`, `error` are ORs of the registered buses.

## Verification

- Spec: hook `code_fam:dec8b10b_hook` (`flow/hooks/code_fam.py`). The manifest lists `tests/spec/code_ref.v`, but it holds no 8b/10b model: the hook writes its own reference `DW_8b10b_dec_ref` (`dec_ref.v` in the job's run directory) from the same self-checked Python 802.3 tables as the encoder. Checks: 20,000-cycle random comparison with that reference, exhaustive enumeration.
- PROVEN for `bytes <= 2`: both disparities x every `data_in` value; `bytes = 4` is SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `bytes=1, k28_5_only=0, en_mode=0, init_mode=1, rst_mode=0, op_iso_mode=0` | PROVEN | PASS / PASS | 314 / 2128.3 um^2 |
| `bytes=2, k28_5_only=1, en_mode=1, init_mode=0, rst_mode=1, op_iso_mode=0` | PROVEN | PASS / PASS | 658 / 4336.7 um^2 |
| `bytes=4, k28_5_only=0, en_mode=0, init_mode=1, rst_mode=0, op_iso_mode=0` | SIM_PASS | PASS / PASS | 1340 / 8836.0 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `cip_8b10b_dec1.v`, config `bytes=1, k28_5_only=0, en_mode=0, init_mode=1, rst_mode=0, op_iso_mode=0`: "running disparity errors never flagged" — caught by the spec check (FAIL).
- `cip_8b10b_enc1.v` (used here for re-encoding), planted against `DW_8b10b_enc`: "D.14.7 under RD+ uses P7 instead of A7" — caught by the encoder's spec check (FAIL).

## Example

```verilog
DW_8b10b_dec #(.bytes(2), .k28_5_only(0), .en_mode(0), .init_mode(1),
               .rst_mode(0), .op_iso_mode(0))
  u_dec (.clk(clk), .rst_n(rst_n), .init_rd_n(init_rd_n), .init_rd_val(1'b0),
         .data_in(cg), .error(err), .rd(rd), .k_char(k), .data_out(d),
         .rd_err(rd_err), .code_err(code_err), .enable(1'b1),
         .rd_err_bus(rd_err_bus), .code_err_bus(code_err_bus));
```
