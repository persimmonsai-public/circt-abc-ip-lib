# DW_fp_div_seq — multi-cycle IEEE 754 floating-point divider

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_div_seq.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_norm.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_rnd.v`, `rtl/dw/cip_fp_rsh.v` |
| ChipWare | [CW_fp_div_seq](CW_fp_div_seq.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_div_seq_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a / b over `num_cyc` clock cycles using a start/complete handshake. z and status equal `DW_fp_div`'s for the same a, b and rnd. Unlike the integer `DW_div_seq` there is no `hold` input, and there is a ninth parameter `internal_reg`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `ieee_compliance` | 0 | Accepted and ignored; 0 behaves like 1, as in `DW_fp_div`. |
| `num_cyc` | 4 | Cycles per operation. Legal range 3 to 2·sig_width + 3. |
| `rst_mode` | 0 | 0 = asynchronous reset, 1 = synchronous (rst_n active low). |
| `input_mode` | 1 | 1 = a, b and rnd registered at the start edge; 0 = read directly. |
| `output_mode` | 1 | 1 = z/status are registers loaded at completion; 0 = computed from the working registers. |
| `early_start` | 0 | 1 = the first step runs in the start cycle on the live a/b (one cycle less latency). |
| `internal_reg` | 1 | Accepted and ignored (no effect on latency or results). |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Dividend: sign, biased exponent, fraction. |
| `b` | input | `sig_width+exp_width+1` | Divisor: sign, biased exponent, fraction. |
| `rnd` | input | 3 | Rounding mode (encoding under Behaviour). |
| `clk` | input | 1 | Clock (rising edge). |
| `rst_n` | input | 1 | Reset, active low; asynchronous or synchronous per rst_mode. |
| `start` | input | 1 | 1 at a rising edge begins an operation, aborting one in progress. |
| `z` | output | `sig_width+exp_width+1` | Result. |
| `status` | output | 8 | Status flags (layout under Behaviour). |
| `complete` | output | 1 | 1 whenever no operation is in progress (also after reset). |

## Behaviour

- rnd encoding (library-defined, may differ from the vendor's; doc/families/fp.md): 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0.
- status[7:0] (library-defined bit positions and semantics, may differ from the vendor's): bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact, 6 huge_int, 7 block-specific.
- Tininess is detected after rounding (tiny = nonzero result whose rounding with an unbounded exponent is below MinNorm, exact or not). Subnormals are produced by gradual underflow.
- Every NaN result is the canonical quiet NaN (sign 0, exponent all ones, fraction `10...0`); no payload is propagated. A quiet NaN operand does not raise invalid; a signaling NaN (fraction MSB 0) does.
- Results that are NaN, inf or zero because an operand was special get only the flag describing z (infinity or zero) and invalid, never tiny, huge or inexact.
- Results (library-defined) as `DW_fp_div`: status[7] = divide by zero, canonical NaN, tininess after rounding.
- Handshake (library-defined; the public material gives the names only): `start` = 1 at an edge begins an operation, aborting any in progress.
- Latency: an operation started at edge t completes after edge t + num_cyc − 1 (early_start = 0) or t + num_cyc − 2 (early_start = 1). `complete` = 1 whenever no operation is in progress, also after reset.
- input_mode = 1: a, b **and rnd** are registered at the start edge. input_mode = 0: they are read directly and must stay stable until complete (and, with output_mode = 0, for as long as z is read).
- output_mode = 1: z/status are registers loaded at completion, holding the last result (0 after reset) while a new one is computed. output_mode = 0: z/status are valid only while complete = 1 after an operation.
- rst_mode = 0 asynchronous, 1 synchronous; rst_n active low. Every register is reset.
- `CW_fp_div_seq` (ChipWare) has a 1-bit `rnd` driving DW `rnd[0]` (0 = nearest-even, 1 = toward zero) with `rnd[2:1]` = 0; its `arch` is accepted and ignored; its defaults are ieee_compliance = 0, num_cyc = 5. Its table describes input_mode/output_mode as "0 = registered"; the wrapper passes them straight through, so 1 = registered here.

## Implementation

- Restoring significand division of the normalized operands: S = num_cyc − 1 steps of KB = ceil((P+3)/(num_cyc−1)) quotient bits each (P = sig_width + 1), two bits at a time (radix 4: the doubled remainder against y, 2y and 3y in parallel); remainder and partial quotient held in registers.
- The operands are normalized once, from the pins at the start edge: the normalized divisor, 3 times it and the result exponent are held in registers (with early_start = 0 the normalized dividend is loaded into the remainder register), so a step is only the quotient rows and the result path only the rounding.
- The final quotient (S·KB bits) and a remainder sticky bit go through the shared rounder `cip_fp_rnd`; special cases are handled as in `DW_fp_div`.
- A down-counter tracks the remaining steps; `complete` = counter is 0.

## Verification

- Spec check: `flow/hooks/fp.py` `seq_check` (manifest `spec_hook: "fp:seq_check"`). The hook drives the clocked protocol in Icarus (inputs change at the falling edge, outputs sampled 1 ns before every rising edge); a Python model of the handshake predicts every sample, every completed result is compared with `fpref.div` (`tests/fp/fpref.py`), and `complete` on every cycle.
- Operations: every (a, b, rnd) at (2, 3) (32,768) and (3, 4) (524,288), shuffled; 60,000 directed + random at fp16 and fp32. Between them: aborts (including at the completing edge), idle gaps, reset pulses mid-operation and, with input_mode = 1, random a/b/rnd on the pins while busy. Every listed operation must be compared at least once, else the check fails as vacuous. Reported SIM_PASS because the protocol sequences are random.
- Netlist: the standard sequential path — `equiv_induct`, else an 8-cycle bounded proof from reset (BOUNDED(8)) plus a 20,000-cycle gate-level simulation with `start` biased to 0.15 (manifest `bias`). The fp16 and fp32 configurations are `sim_only`. No output needs a dont_care mask.

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1, num_cyc=4, rst_mode=0, input_mode=1, output_mode=1, early_start=0, internal_reg=1 | SIM_PASS | PASS / PASS | 439 / 3383.2 um² |
| sig_width=2, exp_width=3, ieee_compliance=1, num_cyc=3, rst_mode=1, input_mode=0, output_mode=0, early_start=1, internal_reg=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 399 / 2526.2 um² |
| sig_width=2, exp_width=3, ieee_compliance=1, num_cyc=7, rst_mode=0, input_mode=0, output_mode=1, early_start=0, internal_reg=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 413 / 2889.0 um² |
| sig_width=3, exp_width=4, ieee_compliance=1, num_cyc=5, rst_mode=0, input_mode=0, output_mode=1, early_start=0, internal_reg=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 539 / 3758.6 um² |
| sig_width=3, exp_width=4, ieee_compliance=1, num_cyc=8, rst_mode=1, input_mode=1, output_mode=0, early_start=1, internal_reg=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 534 / 3733.6 um² |
| sig_width=10, exp_width=5, ieee_compliance=1, num_cyc=6, rst_mode=1, input_mode=1, output_mode=0, early_start=1, internal_reg=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1179 / 8311.7 um² |
| sig_width=23, exp_width=8, ieee_compliance=1, num_cyc=9, rst_mode=0, input_mode=1, output_mode=1, early_start=0, internal_reg=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2416 / 19432.4 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_div_seq.v`: early_start latency off by one — (2, 3), num_cyc = 3, early_start = 1.
- `DW_fp_div_seq.v`: rst_mode = 1 reset acts asynchronously — (3, 4), num_cyc = 8, rst_mode = 1.
- `DW_fp_div_seq.v`: division remainder dropped from the sticky bit — (3, 4), num_cyc = 5.
- `DW_fp_div_seq.v`: input_mode = 1 operand register reloads every cycle — (2, 3), num_cyc = 4, input_mode = 1.
- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on `DW_fp_add` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on `DW_fp_add` fp16 (10, 5), caught by random vectors; shared rounder used by this block.

### Formal (phase 2)

- Properties: `tests/formal/fp/DW_fp_div_seq_props.v` (port level, from the contract), harness `tests/formal/fp/DW_fp_div_seq_fv.v`, settings `tests/formal/fp/DW_fp_div_seq.formal.yaml`.
- What they check: the handshake (`complete` against a ghost step counter: falls at `start`, rises exactly num_cyc − 1 − early_start edges later, `start` aborts and restarts, 1 when idle and after reset); `output_mode = 1`: `z`/`status` 0 after reset, change only at a completion and hold the last result; `output_mode = 0`: checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1` (and the registered outputs 0) while `rst_n` is low; the result equals a `DW_fp_div` instance (same parameters) on the `a`, `b` and `rnd` captured at `start`. That checks the sequencing; DW_fp_div's own value is checked exhaustively by its spec check. With input_mode = 0 the result is checked only while `a`, `b`, `rnd` kept their start-cycle values (the stability rule is not assumed).
- Configurations: the five manifest ones at the (2, 3) and (3, 4) formats, which cover every input_mode / output_mode / early_start / rst_mode / internal_reg class and num_cyc 3, 4, 5, 7 (the upper limit at sig_width 2) and 8. The fp16 and fp32 configurations are left to simulation.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_fp_div_seq`): PROVEN (abc pdr, no helper invariants; the slowest, (3, 4) with num_cyc 5, in 625 s) and COVERED at all five.
- Contract note: with output_mode = 0, `z`/`status` after reset (before any operation) are not 0 (they follow the live operands when input_mode = 0); the header gives a reset value only for output_mode = 1, so none is checked.
- The reference `DW_fp_div` is pulled in with `` `include "/work/rtl/dw/DW_fp_div.v" `` (and `cip_fp_divq.v`), the container's repository mount, because `flow/formal.py` reads only the DUT's own RTL files.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 8: early_start latency off by one, rst_mode = 1 reset acting asynchronously, remainder dropped from the sticky bit, input_mode = 1 operand register reloading every cycle (`tests/controls.d/fp.yaml`); rst_mode = 0 reset made synchronous, `start` not aborting an operation, output_mode = 1 `z` register loaded at every step, `rnd` not registered (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example

```verilog
DW_fp_div_seq #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .num_cyc(4),
                .rst_mode(0), .input_mode(1), .output_mode(1), .early_start(0),
                .internal_reg(1)) u0 (
  .a(a), .b(b), .rnd(rnd), .clk(clk), .rst_n(rst_n), .start(start),
  .z(z), .status(status), .complete(complete));
```
