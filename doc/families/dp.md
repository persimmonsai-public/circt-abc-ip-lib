# Datapath family: sequential/pipelined arithmetic, shifters, misc datapath

Files: `rtl/dw/` (one module per block, plus the helpers `cip_pipe_reg.v`
and `cip_addsub_lane.v`), native `rtl/cw/CW_*.v` for the ChipWare-only
names, wrappers generated from `rtl/cw/tables/dp.py`. Checks:
`tests/spec/dp_chk.v` (combinational, SAT), `tests/spec/dp_ref.v`
(sequential reference models), `flow/hooks/dp.py` (spec hook for the
`_seq` blocks), `tests/manifest.d/dp.yaml`, `tests/controls.d/dp.yaml`.

## Interface sources

Every DesignWare name below was confirmed from its public instantiation
template, `https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`
(generic names from the matching `_inst.vhd`). ChipWare names and
defaults come from the chisel-chipware interface tables
(`chipware/src/CW_<name>.scala`, Apache-2.0). Nothing else was used.

| block | template | ChipWare |
|---|---|---|
| DW_mult_seq, DW_div_seq, DW_sqrt_seq | `DW_mult_seq_inst.v`, `DW_div_seq_inst.v`, `DW_sqrt_seq_inst.v` | CW_mult_seq, CW_div_seq, CW_sqrt_seq (wrappers) |
| DW_mult_pipe, DW_div_pipe, DW_sqrt_pipe, DW_prod_sum_pipe | `<name>_inst.v` | CW_mult_pipe, CW_div_pipe (`arch` accepted, ignored), CW_sqrt_pipe, CW_prod_sum_pipe (wrappers) |
| DW_pl_reg | `DW_pl_reg_inst.v` (enable is `[stages+out_reg-2:0]` with in_reg = 0) | CW_pl_reg (wrapper; enable `stages-1+in_reg+out_reg` bits) |
| DW04_shad_reg | `DW04_shad_reg_inst.v` | CW_shad_reg (wrapper; ChipWare default bld_shad_reg = 0, DW template 1) |
| DW02_mult_2_stage ... DW02_mult_6_stage | `DW02_mult_<n>_stage_inst.v` | CW_mult_n_stage (native, `stages` parameter) |
| DW02_prod_sum, DW02_prod_sum1 | `DW02_prod_sum_inst.v`, `DW02_prod_sum1_inst.v` | CW_prod_sum (wrapper over DW02_prod_sum) |
| DW_squarep | `DW_squarep_inst.v` | CW_squarep |
| DW_addsub_dx, DW_cmp_dx, DW_mult_dx | `<name>_inst.v` | CW_addsub_dx, CW_cmp_dx, CW_mult_dx |
| DW_shifter, DW_sla, DW_sra, DW_lbsh, DW_rbsh | `<name>_inst.v` | CW_shifter, CW_sla, CW_sra, CW_lbsh, CW_rbsh |
| — (no DW template) | `DW_lshiftl`, `DW_lshiftr`, `DW_rotatel`, `DW_rotater`, `DW_shiftdir`, `DW_ashiftr` all return nothing | CW_lshiftl, CW_lshiftr, CW_ashiftr, CW_rotatel, CW_rotater, CW_shiftdir (native) |
| DW_lod, DW_lsd, DW_lza, DW_pricod | `<name>_inst.v` | CW_lod, CW_lsd, CW_lza, CW_pricod |
| DW_norm, DW_norm_rnd | `DW_norm_inst.v`, `DW_norm_rnd_inst.v` | CW_norm (wrapper); no CW_norm_rnd is listed |
| DW01_binenc, DW_decode_en | `DW01_binenc_inst.v`, `DW_decode_en_inst.v` | CW_binenc (native: it has an `ERR` output), CW_decode_en (wrapper) |
| — | — | CW_lzcount (native; no DW part with these ports) |
| — | — | CW_add_seq, CW_sub_seq (native over `cip_addsub_seq`), CW_multadd, CW_div_sat (native) |

Interface notes:
- `DW_sqrt_seq_inst.vhd` omits `num_cyc` from its generic map, but the
  Verilog template passes it positionally (3rd) and ChipWare lists it; it
  is provided.
- The chisel-chipware tables give `product` of CW_mult_pipe and `Z` of
  CW_mult_n_stage as `a_width+b_width-1` bits, which cannot hold the
  product. The DW templates declare `[a_width+b_width-1:0]`; this library
  reads the ChipWare entries the same way (a_width + b_width bits).
- CW_mult_pipe's table says `en` is "active low"; CW_prod_sum_pipe's says
  "0 = stall, 1 = load". All `_pipe` blocks here load on `en = 1`.

## Architecture notes

- **Pipelined blocks** (`_pipe`, `_stage`, CW_mult_n_stage) are the
  combinational block (DW02_mult, DW_div, DW_sqrt, DW02_prod_sum) followed
  by `num_stages - 1` (`n - 1`) registers at the **output**
  (`cip_pipe_reg`). circt-abc does not retime by default, so the registers do not
  split the logic into balanced stages: the critical path is that of the
  combinational block. A retiming step in the flow would be needed to get
  the speed benefit of a real pipeline.
- **Multi-cycle blocks** (`_seq`) really iterate: DW_mult_seq is a
  radix-2^K Horner recurrence (K = ceil(a_width / (num_cyc-1)) bits of `a`
  per cycle, most significant chunk first, signed when tc_mode = 1);
  DW_div_seq does K restoring quotient bits per cycle on |a|, |b| plus a
  sign fix-up; DW_sqrt_seq does K digit-by-digit root bits per cycle.
- DW_addsub_dx uses three lane instances (full width, part 1, part 2) and
  a mux; DW_mult_dx uses a full and two part multipliers. Both are
  correct but larger than a shared-carry-chain/shared-array design.
- DW_squarep is DW02_multp with both operands = a.
- DW_lza is an exact leading-zero count of the difference (subtract, then
  count), not an anticipator; the result lies inside an anticipator's
  one-off tolerance.

## Library-defined behaviour

The public material gives port and parameter names only. Every choice
below is this library's, and every one is pinned by `dp_chk.v` /
`dp_ref.v`.

| block | where the public material is silent | this library |
|---|---|---|
| `_seq` (all three) | start/hold priority | `start = 1` at an edge starts a new operation and aborts one in progress; it wins over `hold` |
| `_seq` | hold | `hold = 1` freezes an operation in progress (no step that edge) |
| `_seq` | latency | with `hold` low, an operation started at edge t completes (`complete` rises, result valid) after edge t + num_cyc − 1 (early_start = 0) or t + num_cyc − 2 (early_start = 1, whose first step runs in the start cycle on the live operands). Legal num_cyc: 3 to the operand width (DW_sqrt_seq: (width+1)/2) |
| `_seq` | complete | 1 whenever no operation is in progress, including after reset |
| `_seq` | input_mode | 1: a/b registered at the start edge. 0: a/b are read directly and must be stable until complete (and while the result is read with output_mode = 0); otherwise the result is undefined |
| `_seq` | output_mode | 1: result outputs are registers, loaded on completion, holding the last result (0 after reset) during the next operation. 0: the working registers drive the outputs; valid only while complete = 1 after an operation |
| `_seq` | rst_mode | 0 = asynchronous, 1 = synchronous, rst_n active low |
| DW_div_seq | remainder sign, divide by 0 | remainder takes a's sign (Verilog `%`; there is no rem_mode); divide-by-zero outputs as DW_div (quotient all ones / saturated by a's sign, remainder = a's low bits) |
| DW_div, DW_div_seq, DW_div_pipe, DW_lp_piped_div | divide by 0 with b_width > a_width | "a's low bits" means a sign-extended (tc_mode = 1) or zero-extended (tc_mode = 0) to b_width bits. Checked by one b_width > a_width configuration per block (SAT for DW_div, simulation and formal for the others) and a planted bug that zero-extends a negative a |
| DW_div_seq | output_mode = 0 after reset | no reset value: until the first operation completes the outputs show the working registers (divide_by_0 = 1; quotient and remainder follow the live operands when input_mode = 0). Only output_mode = 1 resets the outputs to 0. DW_mult_seq's "after reset … product = 0" holds for output_mode = 1; the formal properties check reset values only there |
| DW_sqrt_seq, DW_sqrt_pipe | tc_mode = 1, a < 0 | root of \|a\| (as DW_sqrt) |
| `_pipe` | latency, stall | result valid num_stages − 1 enabled edges after the operands; stall_mode = 0: advance every cycle; 1: all stages advance when en = 1, hold when en = 0; num_stages = 1 is combinational |
| `_pipe` | rst_mode | 0 = no reset, 1 = asynchronous, 2 = synchronous (the ChipWare table gives this encoding); reset clears the output pipeline to 0 |
| `_pipe` | op_iso_mode | accepted and ignored (no functional effect) |
| DW_pl_reg | stages, enables | N = in_reg + stages − 1 + out_reg registers in a chain (N = 0 is a wire). enable[i] loads register i (register 0 from data_in, register i from register i − 1); a register whose enable is low holds, so data behind it stalls while data ahead moves on |
| DW_pl_reg | rst_mode | 0 = asynchronous, 1 = synchronous, rst_n active low; reset clears every register to 0 regardless of enable (the ChipWare table gives both the encoding and the clear) |
| DW_pl_reg | in_reg / out_reg | each only adds a register to the chain; the chain is the same whichever flag supplies it. Both may be 1 (the ChipWare table forbids that for CW_pl_reg; the wrapper does not check) |
| DW04_shad_reg | shadow register | on shad_clk: SE = 0 captures sys_out, SE = 1 shifts toward the MSB taking SI into bit 0; SO = the shadow MSB in both modes (the ChipWare table: "MSB first"); reset is asynchronous active low and clears both registers (the table gives "asynchronous active low") |
| DW04_shad_reg | bld_shad_reg = 0 | no shadow register: shad_out = 0, SO = 0 |
| CW_add_seq, CW_sub_seq | everything after the port list | the `_seq` handshake above; sum = a + b, diff = a − b, unsigned, mod 2^a_width (b zero-extended or truncated to a_width bits); no carry/borrow output |
| CW_multadd | signedness, width | Z = A·B + C mod 2^wZ; TC = 1 makes A, B and C two's complement (each sign-extended), TC = 0 all unsigned |
| CW_div_sat | saturation | the exact quotient (toward zero, including −2^(a_width−1) / −1, which DW_div wraps) clamped to q_width bits: [0, 2^q_width − 1] unsigned, [−2^(q_width−1), 2^(q_width−1) − 1] signed; saturation = 1 when clamped. remainder as DW_div |
| CW_div_sat | divide by zero | divide_by_0 = 1, saturation = 0, quotient = the q_width extreme in a's direction (unsigned: all ones), remainder = a's low bits |
| DW02_mult_n_stage, CW_mult_n_stage | latency | n − 1 registers on CLK, no reset |
| DW02_prod_sum, DW_prod_sum_pipe | extension | each product sign- (TC = 1) or zero-extended, total mod 2^SUM_width |
| DW02_prod_sum1 | C | SUM = A·B + C mod 2^SUM_width (C's signedness is irrelevant at that width) |
| DW_squarep | out0/out1 split | carry-save; only out0 + out1 = a² is specified and checked |
| DW_addsub_dx | modes | simplex: one full-width op with ci1, co2 = its carry/borrow, co1 = 0. Duplex: part 1 (low p1_width bits, ci1 → co1) and part 2 (ci2 → co2). addsub = 1 subtracts with ci as borrow-in; tc = two's complement; avg = exact result halved toward −∞; sat = clamp to the part's range; co = raw unsigned carry/borrow, unaffected by tc/sat/avg |
| DW_cmp_dx | simplex part 1 | lt1/eq1/gt1 always compare the low p1_width bits; signed only when tc = 1 and dplx = 1 |
| DW_mult_dx | duplex placement | product = {a_hi·b_hi, a_lo·b_lo} (part 1 in the low 2·p1_width bits) |
| DW_shifter | sh_mode | 1 = arithmetic shift, 0 = barrel (rotate) |
| DW_shifter | inv_mode | bit 0 = padding value (0/1) for vacated positions; bit 1 = data_in inverted before shifting; data_out never inverted. Right arithmetic shifts with data_tc = 1 fill with the (inverted) data's sign |
| DW_shifter, DW_sla, DW_sra, DW_lbsh, DW_rbsh | negative sh | sh_tc/SH_TC = 1 and a negative amount moves the other way by its magnitude |
| DW_sla, DW_sra | data sign | no DATA_TC input: right shifts fill with A's MSB (A is two's complement) |
| shifters | large amounts | shifts of the width or more leave only fill; rotations are taken mod the width |
| DW_lod | a all ones | enc = all ones, dec = 0 (as DW_lzd for a = 0); dec otherwise marks the most significant 0 |
| DW_lsd | enc, dec | enc = (run of MSB-equal bits) − 1 (a_width − 1 for all-equal); dec = one-hot of the last sign bit, bit a_width − 1 − enc |
| DW_lza | count | exact leading zeros of \|a − b\|, saturated at width − 1 (a = b gives width − 1); a < b uses \|a − b\| |
| DW_pricod | — | cod = one-hot of the most significant 1, zero = (a == 0) |
| DW01_binenc, CW_binenc | which 1, A = 0 | least significant 1 (ChipWare's table); A = 0 gives all ones (CW_binenc also ERR = 1) |
| CW_lzcount | A = 0 | Z = wA truncated to wZ bits, All0 = 1 |
| DW_norm | no 1 in the window | no_detect = 1 and shift = srch_wind − 1 |
| DW_norm | exp_adj, ovfl | exp_offset + shift (exp_ctr = 0) or − shift (exp_ctr = 1), exp_offset unsigned; ovfl = the exact value does not fit exp_width bits |
| DW_norm_rnd | everything after the port list | normalize as DW_norm; b = top b_width bits rounded with guard/sticky (sticky includes sticky_bit); rnd_mode 0 nearest-even, 1 toward zero, 2 +∞, 3 −∞ (a_sign = 1 negative), 4 nearest ties away, 5 away from zero, 6/7 as 0; a carry-out gives b = 10…0 and one less shift; pos = pos_offset ± shift ∓ carry, pos_err = out of range |

## Verification

Combinational blocks: `<ip>_chk` in `tests/spec/dp_chk.v`, written
independently (integer arithmetic, one-position-at-a-time shift loops,
MSB-first scans, defining properties) and SAT-proven at every
configuration except the wide ones listed under `sim_only` (4,000 random
vectors). Sequential blocks: `<ip>_ref` in `tests/spec/dp_ref.v`; the
`_seq` models count cycles and compute the whole result with Verilog
operators, the `_pipe`/`_stage` models delay the operands and compute at
the output. 20,000 cycles each, with biased `start`/`hold`/`en`.
`flow/hooks/dp.py` gives `_seq` configurations with input_mode = 0 sticky
operands (they change 1 cycle in 12) and fails any `_seq` run in which
fewer than 1 in 50 cycles shows a defined, completed result.

Regression (`flow/regress.py --only <this family> -j 6 --out results/agents/fam_dp`):
see `results/agents/fam_dp/summary.md`. Result at the time of writing:

**383/383 jobs passed** (63 names: 40 with their own manifest entry at
120 configurations, 23 generated wrappers).

| check | count | meaning |
|---|---|---|
| spec PROVEN | 75 | SAT proof of `<ip>_chk` over all inputs |
| spec SIM_PASS | 45 | 36 seq/pipe/stage configurations vs `dp_ref.v` (20,000 cycles; every `_seq` run shows 1,236–14,578 cycles with a completed, defined result), 9 wide combinational configurations (4,000 vectors) |
| netlist PASS | 188 + 19 wrappers | formal equivalence of the circt-abc netlist with the RTL, SKY130 HD and Nangate45 |
| netlist BOUNDED(8) + gate sim | 28 + 3 wrappers | all non-wide `_seq` configurations, DW_sqrt_pipe 16-bit/4 stages, DW02_mult_6_stage: induction does not close (see below); 8-cycle bounded proof from reset plus 20,000-cycle gate-level simulation |
| netlist TIMEOUT/SKIPPED + gate sim | 24 + 1 wrapper | `sim_only` (wide) configurations; SAT timeout (300 s) on DW_mult_seq 8x8/num_cyc 3, DW_mult_pipe 8x8/3 stages, DW_mult_dx 10-bit and CW_mult_dx 16-bit: gate-level simulation only |

Why induction does not close on the `_seq` blocks: the circt-abc netlist
names flops `<reg>_bit<i>`, so `equiv_make` cannot pair internal state
registers (counter, operand registers) with the RTL's; only registers
that drive an output directly get paired. The 8-cycle bound is shorter
than a 9-cycle operation, which is why the gate-level simulation is the
real netlist evidence there.

Planted bugs (`tests/controls.d/dp.yaml`, 16 entries, each run with
`CIP_RTL_DIR` pointing at a mutated copy of `rtl/dw`): all 16 caught —
6 by reference-model mismatches (seq/pipe/stage), 10 by SAT
counterexamples.

Bugs found during bring-up: the first spec run caught a real RTL bug in
DW_sla, DW_sra, CW_ashiftr and CW_shiftdir — a right shift by twice the
width or more (`{sign, A} >> mag` on a 2·width vector) returned 0
instead of all sign bits. Fixed by saturating the amount. The existing
DW01_ash and DW_rash use the same idiom; they are only correct while
|SH| < 2·A_width (true at their manifest configurations).

### Added since that run (regressed 2026-10-28)

These blocks have RTL, a reference model or checker, manifest
configurations and a planted-bug control, and elaborate cleanly in
Icarus, Verilator and circt-verilog, but have not been through
`flow/regress.py` or `flow/controls.py` yet.

- DW_pl_reg, CW_pl_reg: `DW_pl_reg_ref` in `dp_ref.v` (an array updated
  last stage first); 5 configurations including N = 0 (a wire) and
  in_reg = out_reg = 1.
- DW04_shad_reg, CW_shad_reg: `DW04_shad_reg_ref` (bit-by-bit shift
  loop); generic two-clock testbench (sys_clk and shad_clk at 10 and
  14 ns periods), 3 configurations.
- CW_add_seq, CW_sub_seq: `CW_add_seq_ref` / `CW_sub_seq_ref`
  (`dp_addsub_seq_ref`: cycle count, then `+`/`-`) under `dp:seq_spec`,
  so input_mode = 0 gets sticky operands and the coverage floor.
- CW_multadd, CW_div_sat: `<ip>_chk` in `dp_chk.v` (wide integer
  models), SAT except the widest configuration of each. Their planted
  bugs mutate `rtl/cw/` (`file: cw/<name>.v`); `flow/controls.py` now
  copies `rtl/cw` too and points `CIP_CW_DIR` at the copy.

## Not implemented

- `DW_lshiftl`, `DW_lshiftr`, `DW_rotatel`, `DW_rotater`, `DW_shiftdir`,
  `DW_ashiftr`: no public template exists (the URLs return nothing), so
  there is no DesignWare name to be compatible with. The ChipWare names
  are native.
- `DW_mult_n_stage` / `DW02_mult_n_stage`: no template. The fixed
  `DW02_mult_2_stage` … `_6_stage` exist and are provided.
- `CW_norm_rnd`: not in the ChipWare tables (DW_norm_rnd is provided).
- `DW_piped_mac` is in the low-power family ([lp.md](lp.md)): it is
  built on DW_lp_pipe_mgr.
- Retimed pipelines: see Architecture notes.
