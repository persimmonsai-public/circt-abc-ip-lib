# DW03_lfsr_scnto — LFSR counter with static count-to

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW03_lfsr_scnto.v`, `rtl/dw/cip_lfsr_next.v` |
| ChipWare | [CW_lfsr_scnto](CW_lfsr_scnto.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_lfsr_scnto_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

An LFSR counter with a parameter `count_to`: `tercnt` is high while the count equals `count_to`, and an enabled step from that state returns the counter to 0. The counter therefore divides by (steps from 0 to `count_to`) + 1. Synchronous load as `DW03_lfsr_load`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |
| `count_to` | 8 | terminal LFSR **state** (compared as `count_to[width-1:0]`) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data` | input | `width` | load value |
| `load` | input | 1 | synchronous load, active low |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock |
| `reset` | input | 1 | asynchronous reset, active low |
| `count` | output | `width` | LFSR state |
| `tercnt` | output | 1 | `count == count_to` |

## Behaviour

- LFSR (library-defined): Fibonacci, XNOR feedback (Xilinx XAPP052's convention): `next = {q[w-2:0], XNOR(taps)}`. All-zeros (the reset value) is on the maximal cycle of `2^w - 1` states; all ones is the lock-up state. Width 1 toggles.
- Polynomials (library-defined): this library's own search, fewest taps first (`rtl/dw/cip_lfsr_next.v`); every one is checked primitive. The tap table covers widths 1-50; other widths: not specified. The vendor's polynomials and shift direction are not public.
- Polarities (library-defined, as `DW03_updn_ctr`): `reset` asynchronous active low -> `count = 0`, `load` synchronous active low -> `count = data` (priority over `cen`), `cen` active high.
- `count_to` is an LFSR state, compared directly with `count` (not a number of steps): `tercnt = count == count_to`; `cen` while `tercnt` returns the counter to 0 — library-defined.

## Implementation

- A `width`-bit register, next state from `cip_lfsr_next`, an equality compare against the constant, and a mux to 0 on terminal count.

## Verification

- Spec: 20,000-cycle random comparison with `DW03_lfsr_scnto_ref` (`tests/spec/code_ref.v`, a model written with tap lists). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=8, count_to=100` | SIM_PASS | PASS / PASS | 33 / 400.4 um^2 |
| `width=4, count_to=9` | SIM_PASS | PASS / PASS | 23 / 227.7 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW03_lfsr_scnto.v`, config `width=4, count_to=9`: "no wrap to 0 at count_to" — caught by the spec check (FAIL).
- `cip_lfsr_next.v` (used by this block), planted against `DW03_lfsr_load` with `width=8`: "non-primitive 8-bit taps" — caught by the spec check (FAIL).

### Formal (phase 1)

- Properties: `tests/formal/code/DW03_lfsr_scnto_props.v` (port level, from the contract), harness `tests/formal/code/DW03_lfsr_scnto_fv.v`, settings `tests/formal/code/DW03_lfsr_scnto.formal.yaml`.
- What they check: reset (asynchronous); load over cen; cen: 0 when tercnt, else the documented LFSR step (polynomial table transcribed as tap numbers); tercnt = (count == count_to[width-1:0]); all ones only when loaded and not yet wrapped; position check (width 4): from 0, count is 0 exactly after a count_to wrap or a multiple of 2^width - 1 steps. Covers: wrap at count_to, a step, lock-up held, load over the wrap, count_to reached by stepping from 0 (a full period is unreachable: count_to lies on the cycle).
- Configurations: every manifest configuration: (width, count_to) = (8, 100), (4, 9).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_lfsr_scnto`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: no wrap to 0 at count_to (`tests/controls.d/code.yaml`); cen over load, count_to compared one value off (`tests/controls.d/formal_cntr.yaml`); non-primitive 8-bit taps is planted against DW03_lfsr_load — all caught.

## Example

```verilog
DW03_lfsr_scnto #(.width(8), .count_to(100))
  u_lfsr (.data(d), .load(load_n), .cen(cen), .clk(clk), .reset(rst_n),
          .count(q), .tercnt(tc));
```
