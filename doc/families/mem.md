# Memories, FIFOs, stacks and clock-domain crossing

This family adds flip-flop RAMs, single- and dual-clock FIFOs and their
controllers, asymmetric-width FIFOs, stacks, and clock-domain-crossing
(CDC) synchronizers. It extends the two blocks that were already in the
library, `DW_ram_r_w_s_dff` and `DW_fifo_s1_sf`, and keeps their
conventions:

- active-low requests;
- `rst_mode` picks async or sync reset with a `generate`;
- an out-of-range RAM address reads 0;
- a push into a full single-clock FIFO is accepted only together with a
  pop;
- `diag_n` is ignored.

All the RTL here is new and written from scratch. Like the rest of the
library, it is not vendor code.

## Blocks

Each interface (module, parameter and port names, order and widths) was
checked against Synopsys's public instantiation template,
`https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`, and,
for the generic names, its `_inst.vhd` twin. ChipWare wrappers follow the
chisel-chipware tables, `chipware/src/CW_<name>.scala`
(github.com/SingularityKChen/chisel-chipware, Apache-2.0). Those tables
supply the defaults and the port order.

| block | what | ChipWare wrapper |
|---|---|---|
| `DW_ram_rw_s_dff` | FF RAM, one shared address, sync write, async read | `CW_ram_rw_s_dff` |
| `DW_ram_2r_w_s_dff` | FF RAM, sync write port, two async read ports | `CW_ram_2r_w_s_dff` |
| `DW_ram_r_w_a_dff` | FF RAM, strobed (asynchronous) write, async read | `CW_ram_r_w_a_dff` |
| `DW_ram_rw_a_dff` | same, one shared address | `CW_ram_rw_a_dff` |
| `DW_ram_2r_w_a_dff` | same, two read ports | `CW_ram_2r_w_a_dff` |
| `DW_ram_2r_2w_s_dff` | FF RAM, 2^addr_width words, two sync write ports, two async read ports | — (not in the ChipWare tables) |
| `DW_fifoctl_s1_sf` | single-clock FIFO controller, static flags | `CW_fifoctl_s1_sf` |
| `DW_fifoctl_s1_df` | single-clock FIFO controller, dynamic flags (`ae_level`, `af_thresh` inputs) | `CW_fifoctl_s1_df` |
| `DW_fifo_s1_df` | `DW_fifoctl_s1_df` + `DW_ram_r_w_s_dff` | `CW_fifo_s1_df` |
| `DW_fifoctl_s2_sf` | dual-clock FIFO controller, static flags, Gray-coded pointers | `CW_fifoctl_s2_sf` |
| `DW_fifo_s2_sf` | `DW_fifoctl_s2_sf` + `DW_ram_r_w_s_dff` written on `clk_push` | `CW_fifo_s2_sf` |
| `DW_asymfifoctl_s1_sf` | single-clock FIFO controller, data_in and data_out of different widths | `CW_asymfifoctl_s1_sf` |
| `DW_asymfifo_s1_sf` | `DW_asymfifoctl_s1_sf` + `DW_ram_r_w_s_dff` | `CW_asymfifo_s1_sf` |
| `DW_asymfifoctl_s1_df` | `DW_asymfifoctl_s1_sf` with dynamic flags (`ae_level`, `af_thresh` inputs, over `DW_fifoctl_s1_df`) | `CW_asymfifoctl_s1_df` |
| `DW_asymfifo_s1_df` | `DW_asymfifoctl_s1_df` + `DW_ram_r_w_s_dff` | `CW_asymfifo_s1_df` |
| `DW_asymdata_inbuf` | the packing stage of an asymmetric FIFO on its own: K narrow pushes → one word push | `CW_asymdata_inbuf` |
| `DW_asymdata_outbuf` | the unpacking stage: one FIFO word → K narrow pops | `CW_asymdata_outbuf` |
| `DW_stackctl` | LIFO controller | `CW_stackctl` |
| `DW_stack` | `DW_stackctl` + `DW_ram_r_w_s_dff` | `CW_stack` |
| `DW_sync` | multi-bit synchronizer, `f_sync_type` stages, optional scan register | `CW_sync` |
| `DW_pulse_sync` | event (pulse) synchronizer, toggle based | `CW_pulse_sync` |
| `DW_pulseack_sync` | event synchronizer with acknowledge | none in the chisel tables |
| `DW_gray_sync` | counter carried across as a Gray code | `CW_gray_sync` |
| `DW_reset_sync` | coordinated clear of two domains | `CW_reset_sync` |
| `DW_data_sync_na` | data-bus synchronizer, no acknowledge | none in the chisel tables |
| `DW_data_sync` | data-bus synchronizer with acknowledge and optional pending word | none in the chisel tables |
| `DW_data_qsync_hl`, `DW_data_qsync_lh` | quasi-synchronous (related, ratio `clk_ratio`) data transfer, fast-to-slow and slow-to-fast | none in the chisel tables |
| `DW_data_sync_1c` | filtered bus synchronizer: `DW_sync` plus a stability filter (`filt_d`) and a skew measurement (`max_skew_d`) | `CW_data_sync_1c` |

The composite blocks instantiate the library's own controller and RAM
(`DW_fifo_s1_df`, `DW_fifo_s2_sf`, `DW_asymfifo_s1_sf`, `DW_stack`). The
CDC blocks instantiate `DW_sync`, except the quasi-synchronous `DW_data_qsync_hl/_lh`, which need no synchronizer.

**Simulation is zero-delay, so metastability is not modelled.** A
synchronizer here is just N flops: the destination sees a value exactly
N clock edges after it was launched. `verif_en`, the vendor's random
extra-delay injection, is accepted and ignored. The checks therefore show
that the logic matches its specification cycle for cycle. They say
nothing about MTBF. Synchronizer flops would also need the usual
synthesis constraints (`dont_touch`, placement close together), which
this flow does not apply.

## Library-defined behaviour

No datasheet was used. Everything below that is not a name or a width is
this library's own choice, and the reference models in
`tests/spec/mem_ref.v` pin each choice down.

### RAMs

| block | choice |
|---|---|
| all | `data_out` does not depend on `cs_n`. An address >= depth reads 0, and a write to it is dropped. |
| `_rw_s_dff` | During a write cycle, `data_out` shows the old word until the clock edge. |
| `_a_dff` (all three) | The write clock is the **rising edge of `wr_n`** (the end of the write strobe). It writes `data_in` to the addressed word when `cs_n` is low. `cs_n`, the address and `data_in` must be stable around that edge. |
| `_a_dff` | `test_mode = 1`: the write clock is `test_clk`. A write happens on its rising edge while `cs_n` and `wr_n` are both low. |
| `_a_dff` | `rst_mode = 1`: the reset is synchronous to the write clock, so it takes effect only on a write-clock edge. `rst_mode = 0` is asynchronous. |
| `DW_ram_2r_2w_s_dff` | When both write ports address the same word in one cycle, port 1's data is written. A read port with `en_rN_n = 1` outputs 0. `rst_n` clears every word (`rst_mode` 0 asynchronous, 1 synchronous). |

### Single-clock FIFOs and stacks

| block | choice |
|---|---|
| `DW_fifoctl_s1_sf` | Push, pop, flag and error rules exactly as `DW_fifo_s1_sf` (see compatibility.md). `we_n` is combinational: it is low in the cycle a push is accepted. `wr_addr` is the next write slot and `rd_addr` the oldest word. `err_mode 0` behaves like `1`. `diag_n` is ignored. |
| `DW_fifoctl_s1_df`, `DW_fifo_s1_df` | `almost_empty = n <= ae_level` and `almost_full = n >= af_thresh`. Both levels are input ports of ceil(log2 depth) bits, so `af_thresh` is at most 2^ceil(log2 depth) − 1 (depth − 1 for a power-of-two depth). Otherwise as `DW_fifoctl_s1_sf`. `DW_fifo_s1_df` `rst_mode` 0..3 works as in `DW_fifo_s1_sf`. |
| `DW_stackctl`, `DW_stack` | A push request wins over a pop requested in the same cycle; the pop is then ignored and is not an error. `error` = push while full, or pop (without a push) while empty. `err_mode 0` latches the error until reset; `1` shows it for that cycle only. `wr_addr` = n, held at depth-1 when full. `rd_addr` = n-1 (the top), or 0 when empty. `data_out` is the top word and is a don't-care when empty. `DW_stack` `rst_mode` 0..3 works as in the FIFOs. |

### Asymmetric FIFOs (`DW_asymfifoctl_s1_sf`, `DW_asymfifo_s1_sf`, and the `_df` pair)

The `_df` pair differs only in the levels: `almost_empty = n <= ae_level`
and `almost_full = n >= af_thresh` from ceil(log2 depth)-bit input ports,
n counted in RAM words (as `DW_fifoctl_s1_df`).

- **RAM and flags.** The RAM word is max(data_in_width, data_out_width)
  bits. One width must be K times the other.
- **Counting.** Flags, `ram_full`, word counting and `error` follow
  `DW_fifoctl_s1_sf`'s rules, counted in RAM words.
- **Refused writes.** A RAM write that cannot be accepted (`ram_full`
  without a word pop in the same cycle) is refused and flagged as an
  error.
- **Narrow input (pack).**
  - K pushes fill a staging register, and the K-th push writes the word.
  - `flush_n = 0` writes the partial word (empty subwords 0) when the
    staging register is not empty. A push in the same cycle becomes the
    first subword of the next word. When the flush itself is refused
    (`ram_full` without a word pop), that cycle has no effect besides
    `error`: the staged subwords stay, and a push in the same cycle is
    dropped.
  - `part_wd` = the staging register holds at least one subword.
  - `full` = `ram_full` and K-1 subwords staged, i.e. the next push would
    be refused.
- **Wide input (unpack).**
  - A push writes a whole word.
  - `data_out` is the current subword of the oldest word. Each pop
    advances one subword, and the K-th pop releases the word.
  - `full` = `ram_full`. `part_wd` = 0, and `flush_n` is ignored.
- **`byte_order`.** 0 puts the first subword in the most significant
  bits (as the chisel-chipware table describes); 1 puts it in the least
  significant bits.
- **`rst_mode`.** 0 is asynchronous and 1 synchronous; the memory is
  reset too.

### Asymmetric data buffers (`DW_asymdata_inbuf`, `DW_asymdata_outbuf`)

- **Packing and unpacking** as the asymmetric FIFO controller above
  (same staging, flush and `byte_order` rules). The wide width must be a
  multiple of the narrow one; equal widths pass words straight through.
- **inbuf.** The K-th push or a flush offers the word: `push_wd_n = 0`
  and `data_out` (combinational), undefined otherwise. A flushed word's
  unfilled subwords are 0 (`flush_value = 0`) or all ones (1).
  `inbuf_full` = K-1 subwords staged; `part_wd` = at least one. The
  buffer does not wait for the FIFO: a word offered while `fifo_full = 1`
  sets `push_error`.
- **outbuf.** `data_out` is the current subword of `data_in` (the FIFO's
  oldest word). A pop while `fifo_empty = 0` advances one subword, and
  the K-th pop pops the FIFO word (`pop_wd_n = 0`, combinational).
  `part_wd` = some subwords of the current word already popped. A pop
  while `fifo_empty = 1` is ignored and sets `pop_error`.
- **Errors and resets.** `push_error`/`pop_error` are registered and
  held until reset. `rst_*_n` is asynchronous, `init_*_n` synchronous;
  both empty the buffer. `err_mode` is accepted and ignored (the
  ChipWare table calls it a placeholder).

### Dual-clock FIFO (`DW_fifoctl_s2_sf`, `DW_fifo_s2_sf`)

- **Pointers.** Pointers count 0 .. 2·depth-1. Each one crosses to the
  other domain as `gray(p + OFF) ^ gray(OFF)`, where
  `OFF = 2^ceil(log2 depth) - depth`.
  - The window [OFF, OFF + 2·depth) of the reflected Gray code is cyclic.
    Its two ends differ only in the MSB.
  - So every pointer step changes exactly one bit, including the wrap,
    for **any** depth, not only powers of two. This was checked
    exhaustively by script for depth 2..39, and for every
    `DW_gray_sync` width 1..7 and offset.
  - The XOR with `gray(OFF)` makes the reset value 0.
- **Synchronizers.** `push_sync` / `pop_sync` = the number of
  synchronizer flops (N >= 1; 0 is treated as 1) that carry the pop
  pointer into `clk_push` and the push pointer into `clk_pop`.
- **Flags.** Each domain computes its flags combinationally from its own
  pointer and the other domain's synchronized pointer. That gives
  `push_*` from `n_push` and `pop_*` from `n_pop`, with the static
  levels and the thresholds of `DW_fifo_s1_sf`.
- **Push and pop.** A push is accepted when `!push_full`, and a pop when
  `!pop_empty`. There is no full-plus-pop exception across domains.
- **Errors.** `push_error` = push while `push_full`. `pop_error` = pop
  while `pop_empty`. `err_mode 0` latches them until reset; `1` shows
  them for that cycle only.
- **Word counts.** `push_word_count` / `pop_word_count` = `n_push` /
  `n_pop`, ceil(log2(depth+1)) bits wide as in the DW template. The
  chisel table gives `pop_word_count` as log2Ceil(depth) bits. That
  cannot hold the value `depth`, so `CW_fifoctl_s2_sf` keeps the
  template's width.
- **Reset.** `rst_mode 1` (FIFO: 1 and 3) resets each domain
  synchronously on its own clock. `rst_n` must then stay low for at least
  one rising edge of **both** clocks. A shorter pulse resets one side
  only, and the two pointers disagree until the next proper reset.
- **Memory.** In `DW_fifo_s2_sf` the memory is written on `clk_push` and
  read asynchronously.
- **Test inputs.** `tst_mode` and `test` are accepted and ignored. No
  scan lock-up latches are inserted (see the latch gap below).

### CDC blocks

| block | choice |
|---|---|
| `DW_sync` | `f_sync_type` (from the chisel-chipware table): 0 = no flops (`data_d = data_s`); 1 = falling-edge then rising-edge flop; 2/3/4 = that many rising-edge flops. The RTL takes `f_sync_type % 8`; 5 to 7 act as 4. `tst_mode 1`: a falling-edge scan register samples `data_s`; while `test = 1` it, not `data_s`, feeds the chain. `rst_d_n` clears every flop asynchronously; `init_d_n` clears them synchronously, each on its own edge. |
| `DW_pulse_sync` | The source flips a toggle per detected event, and the destination turns each toggle change into a one-cycle `event_d`. `pulse_mode`: 0 = every `clk_s` cycle with `event_s = 1`; 1 = rising edge; 2 = falling edge; 3 = any edge. `reg_event 1` takes `event_d` from a flop (one cycle later); `0` takes the edge detector itself. Events closer together than the synchronizer latency can merge. |
| `DW_pulseack_sync` | Same event detection. An event while `busy_s` is dropped. The acknowledge toggle is the synchronized request (`ack_delay 0`) or its `clk_d`-registered copy (`ack_delay 1`), returned through `r_sync_type`. `ack_s` pulses when it arrives (`reg_ack 1`: from a flop), and `busy_s` clears. |
| `DW_gray_sync` | `count_s` advances on `en_s` and wraps after 2^width - 2·offset values. `offset_count_s = count_s + offset`. The crossing carries `gray(count + offset) ^ gray(offset)`, the same cyclic-window idea as the FIFO pointers. `count_d` is the synchronized count on `count_s`'s scale. `reg_count_s` / `reg_offset_count_s = 0` show the value after this cycle's `en_s` (combinational). `pipe_delay` adds 0..2 `clk_s` flops before the crossing. `reg_count_d 1` adds one `clk_d` flop after the decoder. |
| `DW_reset_sync` | A four-phase handshake. Idle source plus `clr_s`, or a request from `clr_d`: `clr_sync_s` pulses and req rises. When the destination sees req: `clr_sync_d` pulses and ack rises. When the source sees ack: req falls. When the destination sees req fall: `clr_cmplt_d` pulses and ack falls. When the source sees ack fall: `clr_cmplt_s` pulses. `clr_d` in an idle destination sets a request flag, carried back with ack and withdrawn when the sequence reaches the destination. `clr_s`/`clr_d` at other times are ignored. `reg_in_prog 1` takes `clr_in_prog_*` from state flops; `0` also raises them in the cycle that starts the phase. `clk_d_faster` is ignored. |
| `DW_data_sync_na` | `send_s` captures `data_s` into a holding register and flips a toggle. Each toggle change seen in `clk_d` loads `data_d` and pulses `data_avail_d`, both from flops. There is no handshake: sends must be spaced by the synchronizer latency. |
| `DW_data_sync` | `send_mode` works like `pulse_mode`. An idle source launches a send. A busy source keeps one pending word with `pend_mode 1`, or drops the send. A send in the cycle the acknowledge arrives, with nothing pending, launches at once. Acknowledge as in `DW_pulseack_sync`. When it arrives, `done_s` pulses and the pending word, if any, is launched. `empty_s = !busy`. `full_s` = busy and no further send can be kept. With `ack_delay 0` the acknowledge leaves before `data_d` is loaded, so a source clock much faster than the destination's can replace the holding register first. Use `ack_delay 1` there. |
| `DW_data_sync_1c` | The ChipWare table names `filt_d` the "filter time" and `max_skew_d` a "max skew detector for data_s bus transition"; the rest is this library's. The synchronized bus s (via `DW_sync`) starts a transition when it changes; the transition ends once s has held for `filt_d` `clk_d` edges (`filt_d = 0`: at the change edge). If s then differs from `data_d`, `data_d` takes s, `data_avail_d` pulses (one cycle, from a flop), and `max_skew_d` records the edges between the transition's first and last change (saturating at 2^(filt_size+1)−1). A transition that returns to the old `data_d` is dropped. |
| `DW_data_qsync_hl`, `DW_data_qsync_lh` | The clocks are related, so there are no synchronizer flops. `send_s` flips a toggle and (`reg_data_s = 1`, always for `_hl`) captures `data_s`; each toggle change seen at a `clk_d` edge pulses `data_avail_d` (from a flop) and (`reg_data_d = 1`, always for `_hl`) loads `data_d`. With `reg_data_s = 0`, `data_s` must stay stable until taken; with `reg_data_d = 0`, `data_d` is the source value itself. Sends must be at least one `clk_d` period apart: two sends inside one period flip the toggle back and are both lost. `clk_ratio`, `tst_mode` and `test` are accepted and ignored. |
| all CDC | `verif_en` is ignored. `tst_mode`/`test` go to the `DW_sync` instances. `rst_*_n` are asynchronous and `init_*_n` synchronous, per domain. |

## Verification

The spec check is `flow/hooks/mem.py` (`spec_hook: "mem:spec"`). It
compares each block cycle by cycle with `<ip>_ref` in
`tests/spec/mem_ref.v`, in random simulation. The reference models are
written differently from the implementations:

- the RAMs use per-word loops;
- the single-clock FIFOs use a queue, or a head index plus a count;
- the dual-clock FIFO uses unbounded integer push/pop totals carried
  through integer delay lines, with no Gray code and no wrapping
  pointers;
- the stack uses an array indexed by the count;
- the CDC blocks carry event counts and binary values through delay
  lines, and the handshakes are explicit state machines.

The hook adds three things the generic testbench lacks:

- **Phased stimulus.** Clocks toggle on whole nanoseconds, ordinary
  inputs change at n+0.25 ns, the `x_late` inputs (the RAM write strobe
  `wr_n`) at n+0.75 ns, and outputs are compared at n+0.5 and n+0.9.
  Nothing changes on a clock edge, not even for a single-clock block with
  falling-edge flops. A write strobe never moves together with its data.
- **Variants.** Every configuration runs under each `x_variants` entry.
  The dual-clock blocks run with half periods of 5/7 ns (destination or
  pop side slower) and 7/3 ns (destination or pop side faster). The
  strobed RAMs run in normal and in test mode, and the asymmetric FIFOs
  with two request biases.
- **Coverage.** `x_cover` outputs must be seen at both 1 and 0, summed
  over the variants, or the check FAILs. The counts land in each spec
  `result.json` (`cover`).

Stimulus lengths: 20,000 one-nanosecond steps per variant, and 40,000
for the dual-clock FIFOs. Request biases keep push and pop rates close,
so the random walk hits both ends. Dual-clock resets last 16 steps
(`x_reset_len`), so both clocks see a synchronous reset.

The regression ran 207 jobs (`results/agents/fam_mem/summary.md`), and all 207
passed: the spec check for every configuration, the netlist check on
both libraries, and every ChipWare wrapper's smoke synthesis.

The netlist check is the generic one: synthesis on SKY130 HD and
Nangate45, then a formal check against the RTL. Where the memory keeps
induction from closing, that is an 8-cycle bounded proof from reset plus
a 20,000-cycle gate-level simulation. The summary is in
`results/agents/fam_mem/summary.md`.

### Added since that run (regressed 2026-10-28)

RTL, reference model in `mem_ref.v` (per-word loops), manifest
configurations and planted bugs, elaboration-checked in Icarus,
Verilator and circt-verilog, but not yet through `flow/regress.py` or
`flow/controls.py`:

- `DW_ram_2r_2w_s_dff`: 3 configurations, including addr_width = 1.
- `DW_asymdata_inbuf`, `DW_asymdata_outbuf` (+ `CW_` wrappers): pack
  ratios 1, 2, 3 and 4, both `byte_order`s, both `flush_value`s.
- `DW_asymfifoctl_s1_df`, `DW_asymfifo_s1_df` (+ `CW_` wrappers): the
  `_sf` RTL and models with the levels moved to ports; pack and unpack
  configurations, both `byte_order`s.
- `DW_data_sync_1c` (+ `CW_`): a new `x_sticky` hook option holds
  `data_s`/`filt_d` for random stretches (two change rates as variants),
  so transitions both settle and overlap.
- `DW_data_qsync_hl`, `DW_data_qsync_lh`: two clock ratios each, every
  `reg_data_s`/`reg_data_d` combination.

### Fill / empty evidence (steps with the reference output at 1, from the spec runs)

Counts are 1 ns steps in which the reference model's output was 1. A
clock with a 5 ns half period has 10 steps per cycle. Every listed output
was also seen at 0. Every RAM, `DW_sync` and `DW_gray_sync` output is
compared at every step (two compares per step).

| block | configs x variants x steps | outputs: fewest steps seen at 1, over the configs (variants summed) |
|---|---|---|
| `DW_ram_rw_s_dff` | 2 x 1 x 20000 | (no flags; data compared every step) |
| `DW_ram_2r_w_s_dff` | 2 x 1 x 20000 | (no flags; data compared every step) |
| `DW_ram_r_w_a_dff` | 2 x 2 x 20000 | (no flags; data compared every step) |
| `DW_ram_rw_a_dff` | 2 x 2 x 20000 | (no flags; data compared every step) |
| `DW_ram_2r_w_a_dff` | 2 x 2 x 20000 | (no flags; data compared every step) |
| `DW_fifoctl_s1_sf` | 3 x 1 x 20000 | empty 1155, full 1017, almost_empty 5600, almost_full 3819, half_full 6023, error 1310, we_n 10195 |
| `DW_fifoctl_s1_df` | 3 x 1 x 20000 | empty 1575, full 1250, almost_empty 8911, almost_full 9056, half_full 6565, error 1460, we_n 10293 |
| `DW_fifo_s1_df` | 4 x 1 x 20000 | empty 1295, full 410, almost_empty 9336, almost_full 8453, half_full 5612, error 1230 |
| `DW_stackctl` | 2 x 1 x 20000 | empty 322, full 8724, error 5260, we_n 14356 |
| `DW_stack` | 3 x 1 x 20000 | empty 259, full 8914, error 5150 |
| `DW_fifoctl_s2_sf` | 3 x 2 x 40000 | push_empty 754, push_full 4338, push_ae 9250, push_af 33353, push_hf 49660, push_error 5142, pop_empty 4982, pop_full 352, pop_ae 29150, pop_af 9536, pop_hf 35482, pop_error 3950 |
| `DW_fifo_s2_sf` | 4 x 2 x 40000 | push_empty 542, push_full 2996, push_error 6364, pop_empty 3566, pop_full 336, pop_error 5058, pop_ae 22198, push_af 27488 |
| `DW_sync` | 5 x 1 x 20000 | (no flags; data compared every step) |
| `DW_pulse_sync` | 4 x 2 x 20000 | event_d 5991 |
| `DW_gray_sync` | 3 x 2 x 20000 | (no flags; data compared every step) |
| `DW_reset_sync` | 2 x 2 x 20000 | clr_sync_s 1720, clr_in_prog_s 16611, clr_cmplt_s 1618, clr_sync_d 1329, clr_in_prog_d 8369, clr_cmplt_d 1306 |
| `DW_data_sync_na` | 2 x 2 x 20000 | data_avail_d 3787 |
| `DW_data_sync` | 3 x 2 x 20000 | empty_s 3445, full_s 14449, done_s 5600, data_avail_d 4935 |
| `DW_pulseack_sync` | 3 x 2 x 20000 | busy_s 20730, ack_s 4413, event_d 3645 |
| `DW_asymfifoctl_s1_sf` | 4 x 2 x 20000 | empty 40, full 620, ram_full 2074, almost_empty 120, almost_full 8087, error 7380, we_n 31169, part_wd 23560 |
| `DW_asymfifo_s1_sf` | 5 x 2 x 20000 | empty 30, full 3875, ram_full 7080, almost_empty 90, almost_full 13234, half_full 13234, error 8493, part_wd 24515 |

### Planted bugs

`tests/controls.d/mem.yaml` held 11 one-line bugs at the time of that run (it now holds 21; the 10 for blocks added since have not been run). Each was applied to
a copy of `rtl/dw` and run through
`CIP_RTL_DIR=<copy> flow/job.py spec`, and **every one gives spec
FAIL**:

- Gray-window offset left in the synchronized pointer (depth 5);
- push pointer taken from the first synchronizer stage;
- `af_thresh` off by one;
- stack push no longer wins over pop;
- strobed RAM's test-mode write ignores `wr_n`;
- `DW_sync` falling-edge stage bypassed;
- `pulse_mode 2` detecting the wrong edge;
- `DW_gray_sync` wrapping at the wrong value;
- `DW_reset_sync` request never withdrawn;
- `DW_data_sync` pending word overwritten;
- asymmetric FIFO flushing an empty staging register.

### Limits of the netlist check

- **Strobed RAMs in normal mode.** For the `_a_dff` RAMs the generic
  gate-level testbench changes all inputs at once. In normal mode the
  write clock is `wr_n` itself, so that would be a race. The netlist
  simulation therefore runs in test mode (`tie_high: [test_mode]`,
  `test_clk` as the clock). The normal-mode write path is covered by the
  bounded proof, which treats every flop as stepping each cycle, so the
  `wr_n`-clocked data path is compared too. The phased spec check covers
  both modes against the reference.
- **`DW_sync` scan path.** The generic single-clock testbench changes
  inputs on the falling edge, which is exactly when the scan register
  samples. The gate-level simulation of `DW_sync` therefore runs with
  `test = 0` (`tie_low`). The spec check drives `test` randomly.

## Not implemented

- **Latch-based RAMs.** The circt-abc flow cannot map a latch. A 1-bit
  `always @* if (en) q = d;` fails on both libraries in the
  `merge_and_map` stage:

  ```
  error: unhandled operation: %0 = "llhd.constant_time"() <{value = #llhd.time<0ns, 0d, 1e>}> : () -> !llhd.time
  error: AIGER export failed for "lat1_residual"
  ```

  The latch survives the LLHD lowering as `llhd.drv %q, %d after %t if %en`
  (no `seq` op is inferred). circt-abc-opt `--abc-bridge` then rejects
  it. Not shipped: `DW_ram_r_w_s_lat`, `DW_ram_rw_s_lat`,
  `DW_ram_2r_w_s_lat`, `DW_ram_r_w_a_lat`, `DW_ram_rw_a_lat`,
  `DW_ram_2r_w_a_lat` and their `CW_` names. The templates exist. The
  same gap is why `DW_fifoctl_s2_sf` inserts no lock-up latches.
- **`DW_ram_r_w_2c_dff`.** The template exists (defaults depth 8,
  mem_mode 5) but nothing public defines `mem_mode`, which selects the
  write/read registers and so the read latency; a guessed encoding would
  silently change when data arrives. Removed 2026-10-29 (clean-room audit
  D4).
- **`DW_fifo_2c_df` / `DW_fifoctl_2c_df`.** Templates exist. Their
  behaviour space is too large to define credibly from the public
  material: `mem_mode` 0..7 (RAM and output pipeline structures),
  `clk_ratio`, `ram_re_ext`, `arch_type`, the clear handshakes
  (`clr_*`, `clr_dual_domain`), and two word counts (`fifo_word_cnt_s`
  versus `word_cnt_s`).
- **Further asymmetric FIFOs.** The dual-clock asymmetric parts and
  `CW_fifoctl_cache`: not done.
