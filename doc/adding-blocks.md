# Adding a block

The rules every block in this library follows. A block is done when every
step below is done; until `flow/regress.py` and `flow/controls.py` have
passed on it, it is marked "not yet regressed" wherever it is listed.

## 1. Is it eligible?

- **A public interface source exists.** For a DesignWare name: the
  instantiation template
  `https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`
  (and its `_inst.vhd` twin for the generic names) must return a module.
  For a ChipWare-only name: its table in chisel-chipware
  (`chipware/src/CW_<name>.scala`, Apache-2.0). No template, no block —
  record it on the family page as out of scope, with the date you checked.
- **Only public information.** Allowed sources are listed in
  [`NOTICE`](../NOTICE): the templates, chisel-interface (legal ranges),
  chisel-chipware (ChipWare names, defaults, port descriptions), public
  standards (IEEE 754, IEEE 1149.1, IEEE 802.3, ...), public instantiations.
  Never a datasheet behind a login, a simulation model or vendor source.
- **The ports must be pinned down.** If a port width depends on a rule
  the public material does not give (example: `DW_lp_fifoctl_1c_df`'s
  RAM address width), the block cannot be matched; do not guess a width.
- **Behaviour that changes what a design computes must not be guessed**
  when a wrong guess would pass silently (example: the `func` encoding of
  `DW_lp_multifunc`). Ask first; the library-defined choices below are
  for details a user can read about, not for selecting a function.

## 2. Interface

- Module, parameter and port names, their **order**, widths and defaults
  exactly as the template. Parameter order matters: templates instantiate
  by position (`DW_lp_piped_mult #(a_width, b_width, id_width, ...)`).
- Where sources conflict (Verilog vs VHDL template defaults, chisel
  tables vs templates), follow the DesignWare template and write the
  conflict on the family page.
- Parameters that only steer implementation or simulation (`arch`,
  `op_iso_mode`, `verif_en`, `err_range`, ...) are accepted and ignored,
  and the RTL header says so.

## 3. RTL

- One module per file: `rtl/dw/<NAME>.v`, or `rtl/cw/CW_<name>.v` for a
  native ChipWare block with no DesignWare equivalent.
- Shared logic goes into internal helpers `rtl/dw/cip_<name>.v` (no vendor
  name). Existing helpers worth reusing: `cip_pipe_reg`, `cip_lp_pipe` /
  `cip_lp_piped` (managed pipelines), `cip_fp_dec`/`norm`/`rnd`/`fxr`
  (floating point), `cip_fx_*` (constant tables).
- **The Verilog subset** that circt-verilog, Yosys, Verilator and Icarus
  all accept, and that circt-abc can map:
  - no functions or tasks (circt-abc does not lower `func.call`);
  - no latches (ABC export fails); no `initial` blocks;
  - no SystemVerilog keywords as identifiers (`small`, `priority`,
    `strong`, ...): Verilator rejects some, the netlist export renames
    ports;
  - no zero-width replication `{0{...}}` and no reversed part-select at a
    legal parameter corner — add a bit or a generate branch instead;
  - constants wider than 32 bits are built from sized vectors
    (`localparam [W-1:0] ONE = 1; ONE << n`), never from `1 << n`;
  - generate blocks are named (`begin : g_x`).
- **Constants** (logarithms, arctangents, 1/π, ...) come from a generator
  script with certified arithmetic (`tests/fxp/gen_ctab.py`,
  `tests/fxp/gen_sctab.py`: 90+ digit `decimal`, asserting every floor is
  exact), never typed in by hand. Extending a table must leave existing
  entries bit-identical; check that.
- **The header comment is the block's contract**: what it computes, every
  library-defined choice (encodings, reset modes, priorities, undefined
  outputs, accuracy), the architecture in one or two sentences, and its
  limits (e.g. `sig_width <= 58`).

## 4. ChipWare

- A ChipWare name that wraps a DesignWare block is **generated**: add an
  entry to `rtl/cw/tables/<family>.py` (format in `rtl/cw/gen_cw.py`) with
  the chisel-chipware parameters, defaults and port order, then run
  `python3 rtl/cw/gen_cw.py`. Never edit a generated wrapper. Regenerating
  must not change any other wrapper (`git status rtl/cw`).
- A ChipWare name with no DesignWare equivalent is written natively in
  `rtl/cw/` and gets its own manifest entry and checker.
- If the chisel-chipware table contradicts the DesignWare template in a
  way the wrapper cannot bridge, leave the wrapper out and say why
  (example: `CW_tap_uc`).

## 5. Specification check

The check must be **independent of the RTL**: written in a different
style, so a shared misunderstanding is unlikely.

| block kind | checker | where |
|---|---|---|
| combinational | `<NAME>_chk` module with an `ok` output, SAT-proven over all inputs (wide configs: `sim_only`) | `tests/spec/<family>_chk.v` |
| sequential | `<NAME>_ref` reference model compared cycle by cycle | `tests/spec/<family>_ref.v` |
| needs more (phased clocks, coverage, exact maths) | a spec hook `flow/hooks/<family>.py:<fn>` | `spec_hook:` in the manifest |

- Reference models use integers, arrays, loops, tasks — whatever the RTL
  does *not* use. Pipelines delay the operands and compute at the output;
  multi-cycle blocks count cycles and compute the result in one step.
- An output the library leaves undefined is driven `X` by the model
  (the comparison skips it) or masked with `dont_care`.
- Clocked blocks with falling-edge flops, several clocks, write strobes or
  inputs that must hold still use the memory family's phased hook
  (`mem:spec`): `x_variants`, `x_late`, `x_sticky`, `x_cover`.
- **Coverage is required**, not assumed: list in `x_cover` every flag that
  must be seen both 0 and 1, or the check passes vacuously.
- **Numerics** (`fxp`, `fp` hooks) are checked against an exact reference
  (`tests/fxp/fxpref.py`, `tests/fp/fpref.py`: `Fraction` / high-precision
  `decimal`, certified floors). A transcendental function gets a written
  accuracy contract (this library uses faithful rounding) and an error
  budget in the RTL header; validate the budget before the regression
  with a bit-accurate model or an exhaustive small-format run, and target
  random vectors at the hard inputs (near 1, near multiples of π/2, ...).

## 6. Manifest

Add the block to `tests/manifest.d/<family>.yaml` (keys documented in
`flow/manifest.py` and at the top of `mem.yaml`):

- `kind`, `category`, `spec_files`, `spec_hook`, `clock`/`clocks`,
  `reset`/`resets`, `bias`, `tie_high`/`tie_low`, `dont_care`, `edge_offset`
  (single clock with falling-edge flops: inputs change that many ns after
  the falling edge instead of on it).
- **Configurations** that reach every parameter value class: each mode
  and encoding, the minimum width, a non-power-of-two size, the corner
  that makes a register chain empty or a ratio equal to 1, both reset
  modes. Put wide configurations (beyond SAT) under `sim_only`.
- Every configuration must elaborate: that is what `flow/lint.py` checks.

## 7. Planted bugs

Add at least one, preferably two, to `tests/controls.d/<family>.yaml`:

- `old` must occur **exactly once** in the target file (`rtl/dw/<file>`,
  or `cw/<file>` for `rtl/cw/`); `params` must be one of the block's
  manifest configurations.
- The bug must be **observable** by the spec check at those parameters.
  Bugs that escape by construction, all seen while building this library:
  a reset change on registers whose contents are invisible until they are
  rewritten; a mutation of a value that is already exactly 0 at the
  only input that reaches it; a branch that one configuration never takes.
  Think it through, or run it on a model.
- For numerics, the best bug is the one that just breaks the error
  budget (e.g. a few iterations short).

## 7a. Formal properties (sequential blocks)

Sequential blocks get port-level properties, following
`flow/formal.py` (the blocks in `tests/formal/{orig,code,jtag}/` show
the pattern):

- `tests/formal/<dir>/<NAME>_props.v`: a module with every DUT port as
  an input, holding `assert` / `assume` / `cover` and ghost state rebuilt
  from the ports. Each property cites the contract row it checks. Never
  derive properties from the RTL; never touch the RTL for formal.
- `tests/formal/<dir>/<NAME>_fv.v`: the harness instantiating the block
  and its properties.
- A `formal:` key in the manifest entry, or a sidecar
  `tests/formal/<dir>/<NAME>.formal.yaml` (fields documented in
  `flow/formal.py`), with narrow explicit configurations that keep every
  mode and reset class. A configuration may override tasks, engine, `k`,
  depth and timeout for itself (e.g. k-induction with `smtbmc bitwuzla`
  for one with a multiplier, BMC with a stated depth for a wide one).
- A reference block the properties instantiate (e.g. `DW_fp_div` to
  compute an expected value) is loaded from the unmodified sources as
  `ref_<NAME>`, so planted bugs never reach it; do not `include` RTL.
- If a proof does not close, helper invariants over internal signals go
  in `tests/formal/<dir>/<NAME>_aux.v` (module `<NAME>_aux`, instantiated
  by the harness as `aux` under `ifdef CIP_AUX`; ports `dut__<sig>` /
  `props__<sig>` are wired by the flow). They only make the port-level
  properties inductive; `DW_fir_seq` is the example.
- Run in the container: `tools/formal/run.sh python3 flow/formal.py
  <NAME>` must report PROVEN and COVERED (or an honest BMC depth with the
  reason). `tools/formal/run.sh python3 flow/controls.py --formal --only
  <NAME>` must catch every planted bug. When it doesn't, the properties
  have a gap: fix them, or add a planted bug that targets the property.

## 8. Documentation

- **Family page** (`doc/families/<family>.md`, or a new one linked from
  `doc/compatibility.md` and `doc/status.md`): the interface-source row,
  every library-defined behaviour in its table, architecture notes, and
  the verification evidence. Until the regression has run, list the block
  under "Added since that run (not yet regressed)".
- **IP page** `doc/ip/<NAME>.md`, following the structure of the existing
  pages: title with the function, the summary table (family, RTL and
  helpers, ChipWare names, interface source, verification status),
  Function, Parameters, Ports, Behaviour, Implementation, Verification,
  Example. Add it to [`doc/ip/README.md`](ip/README.md). Wrapper pages are
  generated: run `python3 doc/gen_cw_pages.py`.
- Update the counts in `README.md` and `doc/status.md`.

## 9. Before you commit

```bash
python3 flow/lint.py DW_new CW_new          # every config elaborates (Icarus, Verilator, circt-verilog)
python3 flow/lint.py --controls             # planted-bug anchors and params
python3 flow/regress.py --only DW_new,CW_new -j 8 --out results/new
python3 flow/controls.py --only DW_new      # every planted bug caught
tools/formal/run.sh python3 flow/formal.py DW_new                         # sequential blocks
tools/formal/run.sh python3 flow/controls.py --formal --only DW_new
```

Only after the last two pass does the block lose its "not yet
regressed" mark. A block that cannot pass (a circt-abc limitation) is not
shipped; record why on the family page.
