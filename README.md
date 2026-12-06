# circt-abc-ip-lib

A synthesizable building-block IP library in the style of Synopsys
DesignWare and Cadence ChipWare. The blocks are written from scratch and
verified with the [`circt-abc`](https://github.com/persimmonsai-public/circt-abc) synthesis flow
(SystemVerilog → CIRCT → ABC, no Yosys in the synthesis path).

- **173 DesignWare-compatible blocks** in `rtl/dw/`. Module, parameter and
  port names follow the public DesignWare interfaces, so existing RTL that
  instantiates `DW01_add`, `DW_fp_mult`, `DW_fifo_s2_sf`, ... elaborates
  against this library unchanged. They cover:
  - integer arithmetic: adders, multipliers, MAC, dividers, square root,
    plus multi-cycle (`_seq`) and pipelined (`_pipe`) variants;
  - IEEE 754 floating point (`DW_fp_*`) at any format;
  - fixed-point exp2, log2, ln, inverse square root, sine/cosine;
  - shifters and normalizers;
  - encoders, Gray code, counters, LFSRs;
  - CRC, ECC, parity, 8b/10b;
  - arbiters;
  - flip-flop RAMs, single-clock, dual-clock and asymmetric FIFOs, stacks;
  - clock-domain-crossing synchronizers;
  - low-power managed pipelines (`DW_lp_*`, `DW_piped_mac`);
  - JTAG: TAP controllers and boundary-scan cells;
  - FIR and IIR filters.
- **146 ChipWare-compatible blocks** in `rtl/cw/`: 130 generated wrappers
  (`gen_cw.py` plus `tables/`) that carry ChipWare's own parameter and
  port names, and 16 native implementations where ChipWare's interface
  has no DesignWare equivalent.
- **Every block is regressed**: the 2026-10-28 run passed all 2,073 jobs
  (spec check, synthesis and netlist check of every configuration on both
  libraries); see [doc/status.md](doc/status.md).
- **Verification at every configuration**, on two public standard-cell
  libraries (SKY130 HD and Nangate45):
  1. **Spec.** The RTL is checked against an independent specification.
     Combinational blocks get a SAT proof over all inputs. Sequential
     blocks are compared cycle by cycle with a reference model.
  2. **Synthesis.** Each block is synthesized through circt-abc.
  3. **Netlist check.** The mapped netlist is checked formally against
     the RTL, or by gate-level simulation where SAT does not finish.

This is not Synopsys or Cadence code. It uses no non-public vendor
information; see [NOTICE](NOTICE) and
[doc/compatibility.md](doc/compatibility.md) for exactly what the
interfaces are based on, and which behaviours are this library's own
choices where the public material is silent.

**Documentation:** the [IP reference](doc/ip/README.md) has a page for every
block (function, parameters, ports, behaviour, verification); new blocks
follow [doc/adding-blocks.md](doc/adding-blocks.md).

## Clean-room rules

Every block here is written from public information only. These rules
apply to every contribution, without exception:

- **Allowed sources** are the ones listed in [NOTICE](NOTICE): Synopsys's
  publicly downloadable instantiation templates (`<NAME>_inst.v` /
  `_inst.vhd`), the Apache-2.0 chisel-interface and chisel-chipware
  interface tables, public instantiations in open-source projects,
  published standards (IEEE 754, IEEE 1149.1, IEEE 802.3, ...), and
  publicly accessible application notes for generic techniques (e.g.
  Xilinx XAPP052 for the LFSR convention).
- **Never use non-public material**: datasheets or user guides behind a
  login, vendor RTL, encrypted or obfuscated sources, simulation models,
  synthesis libraries, generated netlists, or anything received under an
  NDA or a licence agreement. Do not quote or paraphrase it, and do not
  contribute if you have read the vendor implementation of the block you
  are writing.
- **Never reverse engineer** a vendor component: no probing licensed
  models or netlists to infer behaviour, no decompiling, decrypting or
  diffing vendor deliverables, no black-box measurement of licensed parts
  to copy their behaviour into this library. (The open item in
  [doc/status.md](doc/status.md), a licence holder comparing this library
  with the vendor part, can only report that a difference exists; it is
  not a source of code or behaviour for this library.)
- **When the public material is silent, choose and document.** A
  behaviour the sources do not define is this library's own choice: write
  it in the block's header comment and on its family page, marked
  library-defined. If the choice would silently change what a design
  computes (an opcode encoding, a function select), or a port width
  depends on an unpublished rule, do not guess: leave the block out and
  record why on its family page and in
  [doc/compatibility.md](doc/compatibility.md) ("Not provided").
- **Cite the source** of every interface fact on the block's family page
  and IP page, so each one can be traced to public material.

A contribution that cannot show where an interface fact came from is not
accepted. See [doc/adding-blocks.md](doc/adding-blocks.md), section 1.

## Quick start

```bash
tech/fetch_libs.sh                      # stage + normalize the public liberties
python3 flow/regress.py -j 28           # full regression (~30 min) -> results/summary.md
python3 flow/controls.py                # negative controls -> results/controls.md
```

Only the public liberties (`sky130hd`, `nangate45`) are accepted. Another
liberty needs `CIP_ALLOW_PRIVATE_LIB=1`; its output directories get a
`NOT_PUBLISHABLE` file, its `result.json` files `"publishable": false`,
and `summary.md` a warning. Never publish or commit such results.

Synthesize one block by hand:

```bash
python3 flow/run_ip.py --top DW02_mult -G A_width=16 -G B_width=16 \
    --lib sky130hd --out /tmp/mult16 rtl/dw/DW02_mult.v
# netlist: /tmp/mult16/1_synth/DW02_mult.v, area/cells: /tmp/mult16/stat.json
```

`--lib asap7` or `--lib gt3` synthesizes through circt-abc's tech pack of
that name instead of a liberty; `--sta CLK` adds OpenSTA timing to
`stat.json`, and `--retime` turns on circt-abc's register retiming
(`syn.retime.*`; results in [doc/retiming.md](doc/retiming.md)).

Use the library in a design: add `rtl/dw/*.v` (and `rtl/cw/*.v` for
ChipWare names) to the file list. Every file holds one module, written
in the Verilog-2005 subset that circt-verilog, Yosys, Verilator and
Icarus all accept.

## Layout

| path | what |
|---|---|
| `rtl/dw/` | DesignWare-compatible blocks, one module per file |
| `rtl/cw/` | ChipWare-compatible blocks; `gen_cw.py` generates the wrappers |
| `tests/manifest.yaml`, `tests/manifest.d/` | every block, the configurations it is verified at, how (keys documented in `flow/manifest.py`) |
| `tests/spec/`, `tests/fp/` | specification checkers (`*_chk.v`), reference models (`*_ref.v`), the exact floating-point reference (`fpref.py`) |
| `tests/controls.d/` | planted bugs per family, run by `flow/controls.py` |
| `flow/hooks/` | per-family spec checks that need more than SAT or a reference model |
| `flow/run_ip.py` | one block through circt-abc (front end + `circt_flow.stages`) |
| `flow/equiv.py` | RTL vs. netlist formal check (Yosys SAT / equiv_induct) |
| `flow/tb.py` | generated random-simulation testbenches (Icarus) |
| `flow/vecsim.py` | the spec hooks' vector-file simulation: Verilator by default, Icarus per block (`spec_sim`) |
| `flow/regress.py`, `flow/job.py` | the regression |
| `flow/controls.py` | planted-bug negative controls |
| `tech/` | liberty fetch + normalization (the libraries are not committed) |
| `doc/` | [IP reference: one page per block](doc/ip/README.md), [compatibility](doc/compatibility.md), [per-family pages](doc/families/), [rules for adding a block](doc/adding-blocks.md), [flow notes](doc/flow.md), [status](doc/status.md) |
| `results/` | regression output (not committed) |

## Status

See `results/summary.md` after a run; the latest run, and the circt-abc issues it surfaced, are summarized in
[doc/status.md](doc/status.md).

## Requirements

- A built [circt-abc](https://github.com/persimmonsai-public/circt-abc)
  checkout, release 14 or later, next to this one (`../circt-abc`, or set
  `CIRCT_ABC_ROOT`): its
  CIRCT build, `circt-abc-opt`, Yosys and `yosys-abc`. The binaries can
  also be named one by one: `CIRCT_VERILOG`, `CIRCT_OPT`, `CIRCT_ABC_OPT`,
  `YOSYS`, `ABC_BIN`.
- Icarus Verilog for simulation (on `PATH`, or `IVERILOG_BIN`), and
  Verilator for the spec checks' vector-file simulations (on `PATH`, or
  `VERILATOR`; `flow/vecsim.py`). Without Verilator they run in Icarus,
  much more slowly on large blocks.
- Python 3.9+ with PyYAML. The floating-point and fixed-point spec checks also
  need NumPy.
- The spec checks alone (`flow/regress.py --spec-only`) need no circt-abc:
  Yosys with the slang frontend, Icarus Verilog and Python, as in the OSS
  CAD Suite release `tools/ci/oss_cad_suite.sh` installs.

## Releases

Release 1 (tag `release-1`), for circt-abc release 14:

- Synthesis through circt-abc's tech packs (`run_ip.py --lib asap7|gt3`),
  with flow options (`--set`) and OpenSTA timing (`--sta`).
- Register retiming: `flow/retime_sweep.py` (every pipelined block,
  retiming off and on, each retimed run proved), `flow/retime_target.py`
  (retime for a clock period with STA feedback), `flow/yosys_retime.py`
  (the Yosys + ABC yardstick). Results in [doc/retiming.md](doc/retiming.md):
  90 of 90 runs proved; where registers moved, min period 1.69x (ASAP7) and
  1.56x (GT3) better, geometric mean.
- Clock gating stays off by default through the flow option
  `syn.clock_gating.enable`, not the `CIRCT_FLOW_NO_CLOCK_GATING` variable
  that circt-abc release 14 removed.

## Continuous integration

`.github/workflows/ci.yml` runs on every push and pull request: the first
configuration of every block against its specification
(`flow/regress.py --spec-only --quick`), with the OSS CAD Suite release
pinned in `tools/formal/Dockerfile`. It takes a few minutes. Synthesis,
the netlist checks, the full configuration set, the planted-bug controls
and the formal proofs are not run there: they need circt-abc or hours of
compute; run them locally.
