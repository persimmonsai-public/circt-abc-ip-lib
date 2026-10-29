# DW03_lfsr_updn — LFSR up/down counter

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW03_lfsr_updn.v`, `rtl/dw/cip_lfsr_next.v` |
| ChipWare | [CW_lfsr_updn](CW_lfsr_updn.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_lfsr_updn_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

An LFSR counter that steps forwards (`updn = 1`) or backwards (`updn = 0`, the exact inverse step) on each enabled cycle. `tercnt` marks the state before 0 when counting up and state 0 when counting down. There is no load.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `updn` | input | 1 | 1 = step forwards, 0 = step backwards |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock |
| `reset` | input | 1 | asynchronous reset, active low |
| `count` | output | `width` | LFSR state |
| `tercnt` | output | 1 | terminal state for the current direction |

## Behaviour

- LFSR (library-defined): Fibonacci, XNOR feedback (Xilinx XAPP052's convention): `next = {q[w-2:0], XNOR(taps)}`. All-zeros (the reset value) is on the maximal cycle of `2^w - 1` states; all ones is the lock-up state. Width 1 toggles.
- Polynomials (library-defined): this library's own search, fewest taps first (`rtl/dw/cip_lfsr_next.v`); every one is checked primitive. The tap table covers widths 1-50; other widths: not specified. The vendor's polynomials and shift direction are not public.
- Polarities (library-defined): `reset` asynchronous active low -> `count = 0`; `cen` active high.
- `updn = 1` steps forwards, 0 backwards (the exact inverse) — library-defined.
- `tercnt` (library-defined): counting up, on `{1, 0...0}` (whose successor is 0); counting down, on 0. The analogue of `DW03_updn_ctr`'s all-ones / zero.

## Implementation

- A `width`-bit register; `cip_lfsr_next` provides both the forward and the backward step and `updn` selects between them.

## Verification

- Spec: 20,000-cycle random comparison with `DW03_lfsr_updn_ref` (`tests/spec/code_ref.v`, a model written with tap lists). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=2` | SIM_PASS | PASS / PASS | 12 / 117.6 um^2 |
| `width=8` | SIM_PASS | PASS / PASS | 33 / 409.1 um^2 |
| `width=16` | SIM_PASS | PASS / PASS | 79 / 768.2 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `cip_lfsr_next.v` (used by this block), planted against `DW03_lfsr_load` with `width=8`: "non-primitive 8-bit taps" — caught by the spec check (FAIL).

### Formal (phase 1)

- Properties: `tests/formal/code/DW03_lfsr_updn_props.v` (port level, from the contract), harness `tests/formal/code/DW03_lfsr_updn_fv.v`, settings `tests/formal/code/DW03_lfsr_updn.formal.yaml`.
- What they check: reset (asynchronous); cen with updn = 1: the documented LFSR step (polynomial table transcribed as tap numbers); updn = 0: the exact inverse (stepping the new count forwards gives the old one); tercnt = {1, 0...0} up / 0 down, and {1, 0...0} steps to 0; all ones (lock-up) never reached; position check (width 2): count is 0 exactly when the net step count is a multiple of 2^width - 1. Covers: backwards through 0, forwards past tercnt, tercnt down, a full period.
- Configurations: every manifest configuration: width = 2, 8, 16.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_lfsr_updn`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3 (`tests/controls.d/formal_cntr.yaml`): backward step not the inverse, tercnt up on the wrong state, updn inverted — all caught.

## Example

```verilog
DW03_lfsr_updn #(.width(8))
  u_lfsr (.updn(up), .cen(cen), .clk(clk), .reset(rst_n), .count(q), .tercnt(tc));
```
