# DW_crc_s — clocked CRC generator/checker with drain

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_crc_s.v` |
| ChipWare | [CW_crc_s](CW_crc_s.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_crc_s_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A clocked CRC generator/checker that absorbs `data_width` bits of `data_in` per enabled cycle into a CRC register. On request (`drain`) it latches the CRC and shifts it out on `data_out` over the following cycles; otherwise `data_out` passes `data_in` through. `crc_out` always shows the current CRC, `ld_crc_n` loads a CRC value, and `crc_ok` flags that the register holds the residual of a valid record. Polynomial, `crc_cfg` and `bit_order` mean exactly what they mean for [DW_crc_p](DW_crc_p.md).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 16 | width of `data_in` / `data_out` (bits absorbed per cycle) |
| `poly_size` | 16 | CRC width |
| `crc_cfg` | 7 | bit 0: initial value; bits 2:1: final XOR (as `DW_crc_p`) |
| `bit_order` | 3 | stream order and `crc_out` orientation (as `DW_crc_p`) |
| `poly_coef0` | 4129 | polynomial coefficients 15:0 |
| `poly_coef1` | 0 | polynomial coefficients 31:16 |
| `poly_coef2` | 0 | polynomial coefficients 47:32 |
| `poly_coef3` | 0 | polynomial coefficients 63:48 |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | asynchronous reset, active low |
| `init_n` | input | 1 | synchronous reset, active low (not gated by `enable`) |
| `enable` | input | 1 | 0 freezes every register |
| `drain` | input | 1 | latch the CRC and drain it on `data_out` |
| `ld_crc_n` | input | 1 | active low: load the register from `crc_in` |
| `data_in` | input | `data_width` | data word |
| `crc_in` | input | `poly_size` | CRC value to load |
| `draining` | output | 1 | high during the drain cycles |
| `drain_done` | output | 1 | high for the enabled cycle after the last drain cycle |
| `crc_ok` | output | 1 | register holds the residual of a valid record |
| `data_out` | output | `data_width` | `data_in`, or the drained CRC word while draining |
| `crc_out` | output | `poly_size` | current CRC (`R ^ XOROUT`, oriented by `bit_order`) |

## Behaviour

- Polynomial, algorithm, `crc_cfg`, `bit_order` and `crc_out` orientation: as [DW_crc_p](DW_crc_p.md) — library-defined.
- Priority (library-defined): `rst_n` (async) / `init_n` (sync, not gated by `enable`) reset R to INIT and stop draining; `enable = 0` freezes everything; then draining, `ld_crc_n`, `drain`, absorb `data_in`. In the cycle that `ld_crc_n` or `drain` acts, `data_in` is not absorbed (RTL priority).
- Load (library-defined): `ld_crc_n = 0` loads R so that `crc_out == crc_in` the next cycle.
- Drain (library-defined): `drain = 1` latches the CRC; the next `ceil(poly_size/data_width)` cycles put it on `data_out` (highest coefficient first, in `bit_order`'s stream order) and also shift it into R. `draining` is high during those cycles, `drain_done` for the enabled cycle after the last. A partial last word carries zeros after the CRC.
- `data_out` = `data_in` (combinational pass-through) except while draining — library-defined.
- `crc_ok` (library-defined): R equals the residual of a valid record; after a message and its CRC (fed on `data_in`, or drained), `crc_ok = 1`.
- `crc_out` is always valid.

## Implementation

- CRC register R (natural orientation, before XOROUT) updated by the `data_width`-step unrolled serial update each cycle.
- Drain shift register of `ceil(poly_size/data_width)*data_width` bits and a drain counter; the residual compared by `crc_ok` is a constant computed at elaboration.

## Verification

- Spec: 20,000-cycle random comparison with `DW_crc_s_ref` (`tests/spec/code_ref.v`), plus hook `code_fam:crc_s` (`flow/hooks/code_fam.py`): a Python-model sequence (absorb, drain, enable-low, load, record check) and the catalogue check values for CRC-16/IBM-3740 and CRC-32/ISO-HDLC. Result SIM_PASS.
- Netlist: induction does not close for the drain register/counter, so most configurations are BOUNDED(8) plus gate-level simulation.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `data_width=8, poly_size=16, crc_cfg=1, bit_order=0, poly_coef0=4129` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 189 / 1890.6 um^2 |
| `data_width=8, poly_size=32, crc_cfg=3, bit_order=1, poly_coef0=7607, poly_coef1=1217` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 349 / 3587.2 um^2 |
| `data_width=16, poly_size=16, crc_cfg=7, bit_order=3, poly_coef0=4129` | SIM_PASS | PASS / PASS | 192 / 2074.5 um^2 |
| `data_width=3, poly_size=5, crc_cfg=4, bit_order=2, poly_coef0=5` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 74 / 725.7 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_crc_s.v`, config `data_width=8, poly_size=32, crc_cfg=3, bit_order=1, poly_coef0=7607, poly_coef1=1217`: "ld_crc_n load ignores XOROUT" — caught by the spec check (FAIL).

## Example

```verilog
// CRC-16/IBM-3740 over bytes (manifest config)
DW_crc_s #(.data_width(8), .poly_size(16), .crc_cfg(1), .bit_order(0),
           .poly_coef0(4129), .poly_coef1(0), .poly_coef2(0), .poly_coef3(0))
  u_crc (.clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(en),
         .drain(drain), .ld_crc_n(ld_crc_n), .data_in(d), .crc_in(crc_ld),
         .draining(draining), .drain_done(drain_done), .crc_ok(crc_ok),
         .data_out(q), .crc_out(crc));
```
