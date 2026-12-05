# The circt-abc flow, as used here

`flow/run_ip.py` runs one block through circt-abc:

1. `circt-verilog --ir-llhd` with `-G` parameter overrides. The
   elaborated configuration is what gets synthesized, just as a
   DesignWare block is synthesized per instance.
2. `circt-opt` call inlining, then `circt-abc-opt
   --strip-simulation-constructs`, then the explicit LLHD lowering
   sequence. This is the sequence circt-abc's CVA6 driver uses (unroll
   before deseq).
3. circt-abc's own stages from `scripts/circt_flow/stages.py`,
   unmodified: `hw_aggregate_to_comb`, `structural_mapping` (register
   mapping, structural mapper, outlining), `flatten_shell`,
   `merge_and_map` (ABC), `export_netlist`.

Clock gating is off by default (`--clock-gating` turns it on). Whether
to gate a building block's registers is the enclosing design's decision.

## Public liberties need normalization

circt-abc's liberty readers were written against one commercial PDK and
encode its conventions. `tech/normalize_liberty.py` produces a synthesis
view of each public library. The cells, functions and areas stay the
same; the rewrites are:

| rewrite | why |
|---|---|
| `direction : "input"` → `direction : input` | the stub generator only matches the unquoted spelling |
| add `nextstate_type : data` to the flop's D pin | the register mapper finds the D pin only through this attribute, which SKY130 and Nangate omit |
| drop QN outputs from flops | the register mapper accepts only single-output flops. Without this rewrite, Nangate has no usable flop at all |
| unquote `cell("x")`, `pin("x")`, `ff("IQ","IQN")` | the reader keeps the quotes, so `"IQ"` never equals the Q pin's function `IQ` |
| drop dont_use cells | ABC otherwise maps OR gates onto SKY130's `lpflow_inputiso*` isolation cells |

These rewrites are workarounds for limitations in circt-abc. Each one is
a small generalization of `mapper/lib/StructuralMapper/LibertyLibrary.cpp`
or of circt-abc's cell-stub generation. Once circt-abc reads public
libraries directly, the matching rewrite can go.

## Front-end limitations found

- **No Verilog functions in library RTL.** A function call reaches
  `circt-abc-opt` as `func.call`, which it does not register, so calls
  are inlined with `circt-opt` first. After inlining, though, a `?:`
  inside the function body is an `scf.if`, and nothing in this CIRCT
  build lowers it (`--convert-scf-to-cf` is not registered), so ABC's
  AIG export rejects it. The library RTL avoids functions; user RTL that
  uses them hits the same wall.
- **Async vs. sync reset by parameter** (`rst_mode`) has to be a
  `generate` choice between two `always` blocks. A single block of the
  form `always @(posedge clk or negedge rst_a)`, with `rst_a` tied high
  in sync mode, does not infer a synchronous reset in any tool.

## Checking a netlist

`flow/equiv.py` reads the RTL as gold (`read_slang`) and the netlist as
gate. Cell behaviour comes from `read_liberty` without `-lib`, so the
gate side uses the real cell functions.

- **Combinational blocks.** `miter -equiv` plus SAT with
  `-set-def-inputs`. Without that flag, SAT "finds" counterexamples that
  drive X into the inputs. The first pilot run hit exactly this, on the
  signed divider.
- **Sequential blocks.** `equiv_make`/`equiv_simple`/`equiv_induct`.
  The default flow does not retime or re-encode state, so the registers
  correspond. (A retimed run, `syn.retime.enable`, is proved by circt-abc's
  own `syn.retime.verify` instead: [retiming.md](retiming.md).) Blocks whose induction does not close (the FIFO's
  memory) get a bounded proof from reset, reported as `BOUNDED(n)`,
  never as PASS, plus a gate-level random simulation.
- **SAT timeouts.** Wide multipliers and dividers do not finish in
  SAT. Configurations listed under `sim_only` in the manifest skip the
  proof; others fall back to simulation after the 300 s SAT timeout.

Gate-level simulation uses cell models that Yosys writes from the same
liberty functions (`read_liberty; write_verilog`), so simulation and
formal see one cell semantics.

Gate-level flops start at a **random value, not X**. Mapped logic is
X-pessimistic. One example: on Nangate45, a 16x7 FIFO with a synchronous
memory reset. With X-initialized flops, the X survived reset and
`data_out` read X on 271,775 compares. With random initialization, all
20,000 cycles matched the RTL, as did the 8-cycle bounded proof from
reset. A missing or broken reset still shows up under random
initialization, because the random start differs from the reset value.

Synthesis is not deterministic. ABC's `&deepsyn -T` is a CPU-time budget
(see circt-abc's own sampling notes), so reruns can produce different
netlists. Area figures in `results/summary.md` describe one instance
each. They are not a benchmark.
