# Interface compatibility

## What "compatible" means here

- **Names.** Module, parameter and port names are the public ones,
  including case (`DW01_csa`'s and `DW02_multp`'s ports are lowercase). An
  instantiation written for the vendor block, by name or by position,
  elaborates against this library.
- **Widths.** Every port width follows the public width expression.
- **Function.** Wherever the public material defines the function, it
  is implemented exactly that way. Everywhere else, this library makes
  its own choice. Those choices are listed below, and every one is
  pinned by the spec checker in `tests/spec/`, so it cannot change
  silently.
- **Not covered.**
  - Implementation-selection mechanisms (a synthesis tool's `set_implementation`,
    `arch` strings). circt-abc chooses the architecture: `--set-adder-arch`
    for adders, ABC for the rest.
  - Simulation-only parameters (`verif_en`). They are accepted and
    ignored.

Sources: see [NOTICE](../NOTICE). In short, the interfaces come from
Synopsys's public instantiation templates and two Apache-2.0
interface-only Chisel projects. No datasheet was available: Synopsys's
datasheets sit behind a login. (Erratum: from 2026-10-26 to 2026-10-27,
commits `3eec52c`..`97b61d2`, the header of `rtl/dw/DW01_add.v` named its
interface source "public DesignWare Building Block datasheet". That was a
mislabel of the public `DW01_add_inst.v` template, corrected in `a3ac292`;
no datasheet was consulted for it or any other block.) **Treat every behaviour in the table below
as unconfirmed against the real component** until someone with a licence
compares the two by black-box simulation.

## Families

This page covers the original 36 blocks. Each family added since has its
own page, with the same structure: interface sources, every
library-defined behaviour, verification evidence and gaps.

| family | page |
|---|---|
| floating point (`DW_fp_*`) | [families/fp.md](families/fp.md) |
| fixed-point math (`DW_exp2`, `DW_log2`, `DW_ln`, `DW_inv_sqrt`) | [families/fxp.md](families/fxp.md) |
| memories, FIFOs, stacks, clock-domain crossing | [families/mem.md](families/mem.md) |
| CRC, LFSR, parity/ECC, 8b/10b, arbiters, counters | [families/code.md](families/code.md) |
| multi-cycle/pipelined arithmetic, shifters, normalization | [families/dp.md](families/dp.md) |
| low power: pipeline manager, managed pipelines, counters, FIFO | [families/lp.md](families/lp.md) |
| JTAG: TAP controllers, boundary-scan cells | [families/jtag.md](families/jtag.md) |
| FIR and IIR filters | [families/filt.md](families/filt.md) |

## Library-defined behaviour

| block | where the public material is silent | this library |
|---|---|---|
| DW01_sub, DW01_addsub (sub) | CI/CO polarity | CI = borrow-in, CO = borrow-out, both active high |
| DW01_addsub | ADD_SUB encoding | 0 = add, 1 = subtract (matches ChipWare's `SUB`) |
| DW01_incdec | INC_DEC encoding | 0 = increment, 1 = decrement |
| DW01_absval | most negative input | returned unchanged |
| DW01_cmp2 | LEQ encoding | LEQ=0: LT_LE = A<B, GE_GT = A>=B; LEQ=1: A<=B / A>B |
| DW01_csa | carry alignment | carry = {maj[w-2:0], ci} (pre-shifted), co = maj[w-1] |
| DW01_ash, DW_rash | negative SH | SH_TC=1 and SH<0 shifts the other way; right shifts fill with A's sign when DATA_TC=1 |
| DW01_bsh | direction | rotate left (confirmed for CW_bsh) |
| DW01_mux_any | select past the end | reads 0 (also for the bits of a partial last word) |
| DW01_prienc | encoding | INDEX = 1 + position of the most significant 1; 0 when A=0 |
| DW01_satrnd | rounding, overflow | rnd adds din[lsb_out-1] (round half up). ov = the rounded value does not fit the field. With sat=1 the output clamps, with sat=0 it wraps |
| DW02_tree, DW02_multp | which OUT0/OUT1 pair | carry-save reduction. Only OUT0+OUT1 is specified, and only that is checked |
| DW_div | divide by zero | quotient = all ones (unsigned) or saturated by the sign of a (signed); remainder = low bits of a |
| DW_div | rem_mode=0 | modulus takes the sign of b (floor semantics) |
| DW_sqrt | tc_mode=1, negative a | root of \|a\| |
| DW_minmax | ties | lowest index wins |
| DW_lzd | a = 0 | enc = all ones, dec = 0 |
| DW_thermdec | fill rule | b[i] = en & (i <= a) |
| DW03_updn_ctr, DW03_bictr_scnto | polarities | reset asynchronous active low, load synchronous active low (priority over cen), up_dn=1 counts up |
| DW_cntr_gray | `data` coding | data is Gray coded. Priority: init_n, then load_n, then cen |
| DW_ram_r_w_s_dff | rst_mode | 0 = asynchronous reset, 1 = synchronous; out-of-range rd_addr reads 0 and out-of-range writes are dropped |
| DW_fifo_s1_sf | push when full | accepted only if a pop happens in the same cycle. error = push while full without a pop, or pop while empty |
| DW_fifo_s1_sf | err_mode=0 | behaves like err_mode=1: there is no pointer state that could be inconsistent to check |
| DW_fifo_s1_sf | diag_n | ignored (tie high) |
| DW_fifo_s1_sf | data_out when empty | undefined (the RAM word at the read pointer); a don't-care in the checks |

## ChipWare

ChipWare names drop DesignWare's `DW01_`/`DW02_`/`DW03_` prefix. On the
older arithmetic parts the parameters and ports are renamed too: `wA`
for `width`, `Z` for `SUM`/`DIFF`/`PRODUCT`, `SUB` for `ADD_SUB`, `DEC`
for `INC_DEC`, `S` for `SEL`. The newer `DW_` parts keep DesignWare's
names; the counters and the Gray converters `CW_bin2gray`/`CW_gray2bin` use `WIDTH` (counters also `COUNT_TO`), and many ChipWare defaults differ from DesignWare's (see each wrapper's page in [ip/](ip/README.md)). `rtl/cw/gen_cw.py` holds the
whole mapping table. Its source is the interface tables in
chisel-chipware (Apache-2.0); defaults follow those tables.

- `CW_sum` has a `TC` input and an independent output width `wZ`, which
  `DW02_sum` lacks. It is therefore implemented natively, with its own
  spec checker.
- `CW_div` accepts and ignores `arch`.
- No `CW_cmp2` is publicly listed, so none is provided.

## Not provided

Each family page gives the reasons in detail.

- **No public template** (out of scope): the FP internal-format blocks
  (`DW_fp_ifp_conv`, `DW_ifp_*`), FP `_pipe` and `_seq` variants other
  than `DW_fp_div_seq`, `DWF_dp_*`, `DW_debugger`, `DW_bc_6`,
  `DW_mult_n_stage`.
- **Floating point:** `DW_lp_fp_multifunc` (see fixed point); a flush-to-zero
  `ieee_compliance = 0` mode (accepted, behaves like 1).
- **ChipWare names with no chisel-chipware table:** `CW_fp_invsqrt`,
  `CW_fp_square`, `CW_fp_sum3`, `CW_fp_sum4`, `CW_fp_dp2/3/4`. Checked
  2026-12-03 at chisel-chipware `d22243ff4` (2023-10-19, its latest
  commit). Use the DesignWare block: `DW_fp_invsqrt` has the same ports
  (`a`, `rnd`, `z`, `status`); see its page for the NaN and `status`
  behaviour, which is this library's own.
- **Fixed point:** `DW_lp_multifunc` (needs the function-select encoding
  from a public source).
- **Memories / CDC:**
  - the latch RAMs (`_lat`): circt-abc cannot map a latch;
  - `DW_fifo_2c_df`, `DW_fifoctl_2c_df`, `DW_asymfifoctl_2c_df`,
    `DW_stream_sync`: not done yet;
  - `DW_lp_fifoctl_1c_df`: its RAM address width depends on an
    unpublished `ram_depth(depth, mem_mode)` rule.
- **Coding:** `CW_arbiter_2t`. Its public port is named `priority`, a
  SystemVerilog keyword, and the netlist export renames it.
- **JTAG:** `CW_tap_uc` (its ChipWare table's `sentinel_val` width
  conflicts with the DesignWare template).
- **Other:** `DW_dpll_sd`.
