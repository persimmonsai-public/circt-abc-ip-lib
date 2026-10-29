# DW03_lfsr_load — LFSR counter with parallel load

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW03_lfsr_load.v`, `rtl/dw/cip_lfsr_next.v` |
| ChipWare | [CW_lfsr_load](CW_lfsr_load.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_lfsr_load_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit linear feedback shift register counter. Each enabled cycle it advances one LFSR step; a synchronous load replaces the count with `data`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data` | input | `width` | load value |
| `load` | input | 1 | synchronous load, active low |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock |
| `reset` | input | 1 | asynchronous reset, active low |
| `count` | output | `width` | LFSR state |

## Behaviour

- LFSR (library-defined): Fibonacci, XNOR feedback (Xilinx XAPP052's convention): `next = {q[w-2:0], XNOR(taps)}`. All-zeros (the reset value) is on the maximal cycle of `2^w - 1` states; all ones is the lock-up state. Width 1 toggles.
- Polynomials (library-defined): this library's own search, fewest taps first (`rtl/dw/cip_lfsr_next.v`); every one is checked primitive. The tap table covers widths 1-50; other widths: not specified. The vendor's polynomials and shift direction are not public.
- Polarities (library-defined, as `DW03_updn_ctr`): `reset` asynchronous active low -> `count = 0`, `load` synchronous active low -> `count = data` (priority over `cen`), `cen` active high.
- Loading all ones (the lock-up state) stops the counter there.

## Implementation

- A `width`-bit register with the next state from `cip_lfsr_next` (one LFSR step, combinational).

## Verification

- Spec: hook `code_fam:lfsr` (`flow/hooks/code_fam.py`): random comparison with the tap-list reference `DW03_lfsr_load_ref` (`tests/spec/code_ref.v`); every RTL tap mask (widths 1-50) primitive in GF(2); simulated maximal period from reset (width <= 16). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=1` | SIM_PASS | PASS / PASS | 5 / 47.5 um^2 |
| `width=8` | SIM_PASS | PASS / PASS | 29 / 369.1 um^2 |
| `width=13` | SIM_PASS | PASS / PASS | 44 / 575.6 um^2 |
| `width=32` | SIM_PASS | PASS / PASS | 101 / 1360.1 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `cip_lfsr_next.v`, config `width=8`: "non-primitive 8-bit taps" — caught by the spec check (FAIL).

### Formal (phase 1)

- Properties: `tests/formal/code/DW03_lfsr_load_props.v` (port level, from the contract), harness `tests/formal/code/DW03_lfsr_load_fv.v`, settings `tests/formal/code/DW03_lfsr_load.formal.yaml`.
- What they check: reset (asynchronous); load over cen; a cen step is the documented rule `{q[w-2:0], XNOR(taps)}` with the polynomial table transcribed as tap numbers (width 1 toggles); all ones is held exactly when it was loaded (lock-up never entered otherwise); maximal period: from 0, count is 0 again exactly after multiples of 2^width - 1 steps (ghost position, width 4 only: at width 8 PDR did not close within 600 s). Covers: a step, the lock-up state held, a full period (width 4), a load over cen.
- Configurations: width = 1, 8, 13, 32 (the manifest configurations) and 4 (for the period check).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_lfsr_load`): PROVEN (abc pdr) and COVERED at all five.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: non-primitive 8-bit taps (`tests/controls.d/code.yaml`); wrong 13-bit taps, XOR instead of XNOR feedback (width 32), width 1 not toggling (`tests/controls.d/formal_cntr.yaml`) — all caught.

## Example

```verilog
DW03_lfsr_load #(.width(8))
  u_lfsr (.data(d), .load(load_n), .cen(cen), .clk(clk), .reset(rst_n), .count(q));
```
