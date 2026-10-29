# DW03_bictr_dcnto — binary up/down counter with dynamic count-to

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW03_bictr_dcnto.v` |
| ChipWare | [CW_bictr_dcnto](CW_bictr_dcnto.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_bictr_dcnto_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit binary up/down counter with synchronous load, as `DW03_bictr_scnto` but with `count_to` an input. `tercnt` is high while the count equals `count_to`; the counter does not stop or wrap there.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data` | input | `width` | load value |
| `count_to` | input | `width` | value that raises `tercnt` |
| `up_dn` | input | 1 | 1 = count up, 0 = count down |
| `load` | input | 1 | synchronous load, active low |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock |
| `reset` | input | 1 | asynchronous reset, active low |
| `count` | output | `width` | counter value |
| `tercnt` | output | 1 | `count == count_to` |

## Behaviour

- Polarities (library-defined, as `DW03_updn_ctr` / `DW03_bictr_scnto`): `reset` asynchronous active low -> 0, `load` synchronous active low -> `count = data` (priority over `cen`), `cen` active high, `up_dn = 1` counts up.
- Counting wraps modulo `2^width` in both directions.
- `tercnt = (count == count_to)`; no stop or wrap at `count_to` — library-defined.

## Implementation

- A `width`-bit register with an incrementer/decrementer and an equality comparator.

## Verification

- Spec: 20,000-cycle random comparison with `DW03_bictr_dcnto_ref` (`tests/spec/code_ref.v`). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=3` | SIM_PASS | PASS / PASS | 24 / 205.2 um^2 |
| `width=8` | SIM_PASS | PASS / PASS | 71 / 566.8 um^2 |

- No planted bug in `tests/controls.d/code.yaml` targets this block or the files it uses.

### Formal (phase 1)

- Properties: `tests/formal/code/DW03_bictr_dcnto_props.v` (port level, from the contract), harness `tests/formal/code/DW03_bictr_dcnto_fv.v`, settings `tests/formal/code/DW03_bictr_dcnto.formal.yaml`.
- What they check: reset (asynchronous); load over cen; count up / down with wrap, or hold, no stop at count_to; tercnt = (count == count_to input). Covers: counting on past count_to both ways, wrap both ways, a load.
- Configurations: every manifest configuration: width = 3, 8.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_bictr_dcnto`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2 (`tests/controls.d/formal_cntr.yaml`): tercnt on count >= count_to, up_dn inverted — both caught.

## Example

```verilog
DW03_bictr_dcnto #(.width(8))
  u_cnt (.data(d), .count_to(cto), .up_dn(up), .load(load_n), .cen(cen),
         .clk(clk), .reset(rst_n), .count(q), .tercnt(tc));
```
