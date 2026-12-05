# Status (2026-12-03)

## Contents

- **173 DesignWare-compatible blocks** (`rtl/dw/DW*.v`), plus 28
  internal `cip_*` helpers.
- **146 ChipWare-compatible blocks** (`rtl/cw/`): 130 generated wrappers
  and 16 native implementations for ChipWare-only interfaces. (The
  earlier "107 generated + 10 native" was a miscount of the same 117
  files: `gen_cw.py` wrote 105 wrappers, and 12 were native.)
- **Every block is regressed** (the 2026-10-28 run below), including
  the 43 DesignWare and 29 ChipWare blocks added on 2026-10-27. The
  planted-bug controls of those additions have not all been run through
  `flow/controls.py` yet; each block's page says which.

| family | blocks | page |
|---|---|---|
| original set: arithmetic, comparators, shifters, encoders, Gray code, counters, FIFO, RAM | 36 | [compatibility.md](compatibility.md) |
| floating point | 24 (3 new: log2, ln, sincos) | [families/fp.md](families/fp.md) |
| fixed-point math (exp2, log2, ln, inverse square root, sine/cosine) | 5 (1 new) | [families/fxp.md](families/fxp.md) |
| memories, FIFOs, stacks, CDC | 30 (9 new) | [families/mem.md](families/mem.md) |
| CRC, LFSR, parity/ECC, 8b/10b, arbiters, counters | 18 | [families/code.md](families/code.md) |
| multi-cycle/pipelined arithmetic, shifters, normalization | 33 (2 new) + 13 native CW (4 new) | [families/dp.md](families/dp.md) |
| low power: pipeline manager, managed pipelines, counters, FIFO | 13 (new) | [families/lp.md](families/lp.md) |
| JTAG: TAP controllers, boundary-scan cells | 11 (new) | [families/jtag.md](families/jtag.md) |
| FIR and IIR filters | 4 (new) | [families/filt.md](families/filt.md) |

## Formal properties

73 sequential blocks have port-level properties (every cover reached):
- phases 0–1 (FIFOs, stacks, RAMs, arbiters, counters, LFSRs, the JTAG
  TAP): 35 blocks, 118 configurations proven unbounded (`abc pdr`), 109
  planted bugs all caught;
- phase 2 (`_seq` handshakes, `_pipe`/`_stage` pipelines, the low-power
  managed pipes, `DW_tap_uc` and the boundary-scan cells): 38 blocks, 133
  configurations, 131 proven and 2 checked by BMC to a stated depth, 144
  planted bugs all caught.

See `flow/formal.py` and each block's IP page. Run with the formal container:
`tools/formal/run.sh python3 flow/formal.py <NAME>`.

## Regression (2026-10-28)

`flow/regress.py` over every manifest entry and ChipWare wrapper: 2,058
jobs, all passing. 642 configurations each get a spec check, and
synthesis plus a netlist check on SKY130 HD and on Nangate45.

| check | count | meaning |
|---|---|---|
| spec PROVEN | 286 | SAT proof over all inputs, or exhaustive enumeration |
| spec SIM_PASS | 356 | simulation against an independent reference model or vector set |
| netlist PASS | 790 | complete formal equivalence of the netlist with the RTL |
| netlist BOUNDED(8) + sim | 358 | sequential: 8-cycle bounded proof from reset, plus gate-level simulation |
| netlist SKIPPED + sim | 201 | `sim_only` configurations: gate-level simulation |
| netlist TIMEOUT + sim | 58 | the SAT check did not finish; gate-level simulation passes |
| gate-level simulation in Verilator | 9 | over Icarus's 1 h limit (fp32 `DW_fp_sincos`, `DW_fp_log2`, `DW_fp_dp3`, fp16 `DW_fp_sincos` in radians, the default `CW_sincos` and `CW_fp_sincos`); the same testbench passes in Verilator in seconds |

The run also covered `DW_ram_r_w_2c_dff`, removed the next day (its
`mem_mode` encoding is not public); its jobs are not counted here.

## CW_fp_sincos at binary32 (2026-12-03)

Until now `CW_fp_sincos` was run only as a ChipWare wrapper smoke job, at
its table default (sig_width 33, exp_width 6). It now has its own
manifest entry, checked with `DW_fp_sincos`'s accuracy contract, at eight
configurations: (2, 3) and (3, 4) and fp16 with the argument in half
turns, (2, 3) in radians, binary32 in both argument modes and with
`ieee_compliance` 0, and the default (33, 6).

- Spec check: passes at all eight (exhaustive, PROVEN, up to fp16;
  60,000 directed and random vectors at binary32 and (33, 6), now
  simulated in Verilator in seconds each).
- Netlist check: passes on both libraries at (2, 3) in both argument
  modes, (3, 4) and fp16. The binary32 and (33, 6) netlist checks were
  still running at this release. The wrapper only passes its parameters
  to `DW_fp_sincos`, whose binary32 netlists passed on both libraries in
  the 2026-10-28 run.

## Regression (2026-10-27, before the blocks added that day)

`flow/regress.py -j 28` passed all 1559 jobs. The jobs cover 141
manifest entries at 484 configurations, each on SKY130 HD and Nangate45,
plus 107 ChipWare wrapper smoke jobs. Under full load the run takes about
an hour; the largest gate-level simulations (fp32 `DW_fp_dp3`, 32-bit
`DW_exp2`) need up to an hour each, so `flow/tb.py` allows 3600 s.

| check | count | meaning |
|---|---|---|
| spec PROVEN | 254 | SAT proof over all inputs, or exhaustive enumeration of every input (and rounding mode) |
| spec SIM_PASS | 230 | random/directed simulation against an independent reference model or vector set |
| netlist PASS | 683 | complete formal equivalence of the circt-abc netlist with the RTL |
| netlist BOUNDED(8) + sim | 202 | sequential blocks where induction does not close: 8-cycle bounded proof from reset, plus gate-level simulation |
| netlist sim only | 190 | wide arithmetic/floating point (`sim_only`, or SAT timeout): gate-level simulation |

`flow/controls.py`: **88 of 88 planted bugs caught**. That is 84
one-line RTL bugs across all families, caught by the spec checks, and 4
single-gate netlist corruptions, caught by both formal and simulation.
See `results/controls.md`.

## Bugs found during bring-up

- **`DW01_ash`/`DW_rash`** (original set): a shift of 2·A_width or more
  returned 0 instead of the sign fill. The datapath family found this in
  its own shifters, which shared the idiom. Fixed, and the configurations
  that reach the case are now in the manifest.
- **Datapath family's own shifters** (`DW_sla`, `DW_sra`, `CW_ashiftr`,
  `CW_shiftdir`): the same bug. Fixed before hand-off.
- **Checker bugs** (original set): `DW01_inc_chk` wrap-around and a
  `DW01_ash_chk` signedness slip. The RTL was correct in both cases.
- **Harness bugs:**
  - SAT counterexamples on X inputs
  - a missing `memory` pass
  - timeout detection on the echoed script
  - tool errors reported as FAIL
  - `$urandom % 0` for reset-but-no-clock blocks
  - negated `dont_care`
  - the simulation timeout under full load
  - colliding control work directories
  - a hook module shadowing Python's `code`

## circt-abc issues found (worked around here, not fixed)

1. **Liberty reader is PDK-specific.** Worked around with
   `tech/normalize_liberty.py`; see [flow.md](flow.md).
2. **Verilog functions and tasks:** `func.call` and `scf.if` are not
   lowered, so the library avoids both.
3. **Latches cannot be mapped.** ABC export fails on
   `llhd.constant_time`, so the `_lat` RAMs are not shipped.
4. **Keyword-named ports are renamed on export** (`priority` →
   `priority_0`), which changes the netlist's interface. `CW_arbiter_2t`
   is not shipped because of this.
5. **Flops are named `<reg>_bit<i>`.** `equiv_make` therefore cannot
   pair state registers with the RTL's, and induction does not close on
   multi-cycle state machines. That is why there are 202 BOUNDED results.
   A name map from the flow would turn most of them into full proofs.
6. **No adder architecture under area recovery.** The 32-bit
   `DW01_add` maps to a ripple although Brent-Kung was requested. The
   flow does no timing-driven synthesis, and by default no retiming, so
   `_pipe` registers sit at the output (`syn.retime.enable` spreads them
   into the logic: [retiming.md](retiming.md)).

## Open

- **Behaviour against the real components.** Everything marked
  library-defined is this library's choice. That includes the
  floating-point `rnd`/`status` encodings, which may differ from the
  vendor components'. A licensed side-by-side
  simulation against the vendor models is the only way to confirm
  behaviour.
- **No timing.** This repo has no timing analysis (no OpenSTA run).
  Area figures are one synthesis instance each.
- **Blocks not provided:** see compatibility.md, "Not provided".
