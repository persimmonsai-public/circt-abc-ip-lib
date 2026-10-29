# DW03_bictr_decode — binary up/down counter with one-hot decoded output

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW03_bictr_decode.v` |
| ChipWare | [CW_bictr_decode](CW_bictr_decode.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_bictr_decode_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit binary up/down counter with synchronous load whose state is presented only in decoded form: `count_dec = 1 << count`. `tercnt` is high on all ones when counting up and on zero when counting down.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width (the output is `2^width` bits) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data` | input | `width` | load value |
| `up_dn` | input | 1 | 1 = count up, 0 = count down |
| `load` | input | 1 | synchronous load, active low |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock |
| `reset` | input | 1 | asynchronous reset, active low |
| `count_dec` | output | `1<<width` | one-hot count, `1 << count` |
| `tercnt` | output | 1 | terminal count for the current direction |

## Behaviour

- Polarities (library-defined, as `DW03_updn_ctr`): `reset` asynchronous active low -> 0, `load` synchronous active low -> `count = data` (priority over `cen`), `cen` active high, `up_dn = 1` counts up; counting wraps.
- `count_dec = 1 << count`.
- `tercnt` (library-defined, as `DW03_updn_ctr`): all ones counting up, zero counting down.

## Implementation

- A `width`-bit binary register with an incrementer/decrementer and a `width`-to-`2^width` decoder.

## Verification

- Spec: 20,000-cycle random comparison with `DW03_bictr_decode_ref` (`tests/spec/code_ref.v`). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=3` | SIM_PASS | PASS / PASS | 27 / 220.2 um^2 |
| `width=5` | SIM_PASS | PASS / PASS | 76 / 473.0 um^2 |

- No planted bug in `tests/controls.d/code.yaml` targets this block or the files it uses.

### Formal (phase 1)

- Properties: `tests/formal/code/DW03_bictr_decode_props.v` (port level, from the contract), harness `tests/formal/code/DW03_bictr_decode_fv.v`, settings `tests/formal/code/DW03_bictr_decode.formal.yaml`.
- What they check: the count is not a port, so a ghost count (reset, load over cen, up / down with wrap) is rebuilt from the controls; count_dec = 1 << count (asynchronous reset included); tercnt = all ones up / zero down. Covers: wrap both ways, a load, tercnt both ways.
- Configurations: every manifest configuration: width = 3, 5.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_bictr_decode`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2 (`tests/controls.d/formal_cntr.yaml`): decoded output bit-reversed, tercnt down one count early — both caught.

## Example

```verilog
DW03_bictr_decode #(.width(3))
  u_cnt (.data(d), .up_dn(up), .load(load_n), .cen(cen), .clk(clk),
         .reset(rst_n), .count_dec(q_onehot), .tercnt(tc));
```
