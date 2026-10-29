# Coding family: CRC, LFSR counters, parity / ECC, 8b/10b, arbiters

Blocks in `rtl/dw/`, ChipWare wrappers in `rtl/cw/`, checks in
`tests/spec/code_chk.v`, `tests/spec/code_ref.v` and `flow/hooks/code_fam.py`,
configurations in `tests/manifest.d/code.yaml`, planted bugs in
`tests/controls.d/code.yaml`.

**Every behaviour marked "library-defined" below is this library's own
choice.** The public material (instantiation templates and the
chisel-chipware interface tables) gives names, widths and a one-line purpose
per port, nothing more. Each choice is pinned by a spec check, so it cannot
change silently, but none of it has been compared with the vendor
components.

## Blocks

Interface source for every DW block: Synopsys's public template
`https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`, with
`_inst.vhd` for the generic names (the Verilog templates instantiate by
position). ChipWare interfaces: chisel-chipware's `chipware/src/CW_*.scala`.

| block | what | CW counterpart |
|---|---|---|
| `DW_crc_p` | parallel (combinational) CRC generator/checker | `CW_crc_p` (generated) |
| `DW_crc_s` | clocked CRC generator/checker with drain | `CW_crc_s` (generated) |
| `DW04_par_gen` | parity generator/checker | `CW_par_gen` (generated) |
| `DW_ecc` | SECDED generate/check/correct | `CW_ecc` (generated) |
| `DW_8b10b_enc` | 8b/10b encoder, 1-16 bytes | `CW_8b10b_enc` (generated) |
| `DW_8b10b_dec` | 8b/10b decoder with code / disparity errors | `CW_8b10b_dec` (generated) |
| `DW_8b10b_unbal` | "will this character flip the disparity" | `CW_8b10b_unbal` (generated) |
| `DW03_lfsr_load` | LFSR counter with load | `CW_lfsr_load` (generated) |
| `DW03_lfsr_scnto` | LFSR counter, static count-to | `CW_lfsr_scnto` (generated) |
| `DW03_lfsr_dcnto` | LFSR counter, dynamic count-to | `CW_lfsr_dcnto` (generated) |
| `DW03_lfsr_updn` | LFSR up/down counter | `CW_lfsr_updn` (generated) |
| `DW03_bictr_dcnto` | binary up/down counter, dynamic count-to | `CW_bictr_dcnto` (generated) |
| `DW03_bictr_decode` | binary up/down counter, one-hot output | `CW_bictr_decode` (generated) |
| `DW_arb_sp` | arbiter, static priority | `CW_arbiter_sp` (hand-written) |
| `DW_arb_dp` | arbiter, dynamic priority | `CW_arbiter_dp` (generated) |
| `DW_arb_2t` | arbiter, priority tier then round robin | none (see below) |
| `DW_arb_fcfs` | arbiter, first come first served | `CW_arbiter_fcfs` (hand-written) |
| `DW_arb_rr` | arbiter, round robin | `CW_arbiter_rr` (generated) |

Internal helpers (no vendor name): `cip_lfsr_next` (one LFSR step, both
directions), `cip_8b10b_enc1` / `cip_8b10b_dec1` (one byte of the code).

`DW04_par_gen`: the scope asked for "DW_par_gen?"; `DW_par_gen_inst.v`,
`DW01_par_gen_inst.v` and `DW_parity_inst.v` do not exist (HTTP 404),
`DW04_par_gen_inst.v` does.

`CW_arbiter_sp` and `_fcfs` are hand-written because their public
interfaces have no `init_n` / `enable`; the wrappers tie them to 1, which
`gen_cw.py`'s table format cannot express.

## Library-defined behaviour

### CRC (`DW_crc_p`, `DW_crc_s`)

| item | this library |
|---|---|
| polynomial | `x^poly_size + sum c_i x^i`, `c = {poly_coef3, poly_coef2, poly_coef1, poly_coef0}[poly_size-1:0]` (4129 = 0x1021, CRC-16-CCITT, the default). The usual "normal" catalogue notation |
| algorithm | MSB-first shift register: `fb = R[msb] ^ bit; R = (R << 1) ^ (fb ? poly : 0)`, one data bit per step |
| `crc_cfg[0]` | initial value: 0 = all zeros, 1 = all ones |
| `crc_cfg[2:1]` | final XOR: 0 none, 1 all ones, 2 `...0101`, 3 `...1010` (in coefficient order) |
| `bit_order` | 0: `data_in[msb]` first, CRC natural. 1: `data_in[0]` first, CRC reflected. 2: bytes from the most significant, each LSB first, reflected. 3: bytes from the least significant, each MSB first, natural. "Byte" = 8 bits when `data_width % 8 == 0`, else the whole word |
| catalogue mapping | `bit_order` 1 (little-endian byte packing) and 2 (big-endian packing) give the catalogue's refin=refout=true CRCs; 0 (big-endian) and 3 (little-endian) give refin=refout=false |
| `crc_out` orientation | natural: `crc_out[i]` = coefficient i; reflected: `crc_out[i]` = coefficient `poly_size-1-i` |
| `DW_crc_p.crc_ok` | `crc_in == crc_out` (data_in plus crc_in form a valid record) |
| `DW_crc_s` priority | `rst_n` (async) / `init_n` (sync, not gated by enable) reset R to INIT and stop draining; `enable = 0` freezes everything; then draining, `ld_crc_n`, `drain`, absorb `data_in` |
| `DW_crc_s` load | `ld_crc_n = 0`: R loaded so that `crc_out == crc_in` the next cycle |
| `DW_crc_s` drain | `drain = 1` latches the CRC; the next `ceil(poly_size/data_width)` cycles put it on `data_out` (highest coefficient first, in `bit_order`'s stream order) and also shift it into R. `draining` is high during those cycles, `drain_done` for the enabled cycle after the last. A partial last word carries zeros after the CRC |
| `DW_crc_s.data_out` | `data_in` (combinational pass-through) except while draining |
| `DW_crc_s.crc_ok` | R equals the residual of a valid record: after a message and its CRC (fed on `data_in`, or drained), `crc_ok = 1` |

### Parity / ECC

| item | this library |
|---|---|
| `DW04_par_gen.par_type` | 0 = even parity (`parity = ^datain`), 1 = odd (`~^datain`) |
| `DW_ecc` code | extended Hamming: data bit i at Hamming position `pos(i)` = the (i+1)-th integer >= 3 that is not a power of two; check bit k < chkbits-1 covers the positions with bit k set; check bit chkbits-1 = overall even parity of data and the other check bits. Fits exactly the public range limit `width <= 2^(chkbits-1) - chkbits`. (Hsiao codes are also common; not chosen) |
| `DW_ecc` syndrome | `{total parity of datain and chkin, recomputed check bits ^ chkin[low]}` |
| `DW_ecc` flags | `err_detect` = syndrome != 0. Correctable = odd parity and the low syndrome is 0 (parity bit), a power of two (check bit) or a data position. `err_multpl` = detected and not correctable (double errors, and odd parity pointing at an unused position) |
| `DW_ecc` correction | `gen = 0`, `correct_n = 0`, correctable: the bad data bit is flipped back on `dataout`, or the bad check bit on `chkout` when `synd_sel = 0` |
| `DW_ecc.chkout` | `gen = 1`: the check bits. `gen = 0`: `synd_sel = 0` the (corrected) `chkin`, `synd_sel = 1` the syndrome. With `gen = 1` the flags are 0 and `dataout = datain` |

### 8b/10b

The code itself is IEEE 802.3 clause 36 (5b/6b, 3b/4b, D.x.A7 rule, the 12
special code-groups, the 36.2.4.4 running-disparity rules). Library-defined:

| item | this library |
|---|---|
| bit placement | `data_in` byte = HGFEDCBA, A = bit 0. Code-group `abcdei fghj` with `a` in the MSB of its 10-bit field |
| lanes | the most significant byte / 10-bit field is first in time; the disparity chains from it to the least significant |
| `rd` encoding | 0 = RD-, 1 = RD+. Reset value RD- |
| encoder timing | `data_out` and `rd` are registers; `rd` is the disparity the next data will be encoded with |
| decoder timing | every output registered; `rd` = disparity after the last decoded code-groups |
| `en_mode` | 0: `enable` ignored; 1: registers update only when `enable = 1` |
| `init_mode` | `init_rd_n = 0` (sync): mode 0 sets `rd = init_rd_val` and nothing else happens that cycle; mode 1 encodes/decodes this cycle's data starting from `init_rd_val` |
| `rst_mode` | 0 asynchronous, 1 synchronous `rst_n`; reset clears every register |
| `k_char` with a non-special byte | encoded as the data character |
| `k28_5_only = 1` | encoder: `k_char = 1` always sends K28.5. Decoder: only K28.5 is a valid special code-group, the other 11 are code errors |
| decoder errors | code error = valid in neither disparity column; RD error = valid only in the other column. A code-error byte decodes as 0x00, `k_char = 0`. `rd` follows the 802.3 sub-block rules on the received bits even after an error |
| `op_iso_mode` | accepted, ignored |
| `DW_8b10b_unbal` | 1 when the character's code-group has disparity +-2 (it flips RD); `k28_5_only` and non-special `k_char` as for the encoder |

### LFSR counters

| item | this library |
|---|---|
| LFSR | Fibonacci, XNOR feedback (Xilinx XAPP052's convention): `next = {q[w-2:0], XNOR(taps)}`. All-zeros (the reset value) is on the maximal cycle of `2^w - 1` states; all ones is the lock-up state. Both statements apply from width 2: at width 1 the state toggles 0 ↔ 1, so there is no lock-up state |
| polynomials | this library's own search, fewest taps first (`rtl/dw/cip_lfsr_next.v`); every one is checked primitive |
| polarities | as `DW03_updn_ctr`: `reset` async active low -> 0, `load` sync active low (priority over `cen`), `cen` active high |
| `count_to` (scnto, dcnto) | an LFSR **state**, compared directly with `count` (`tercnt = count == count_to`); `cen` while `tercnt` returns the counter to 0, so it divides by (steps from 0 to `count_to`) + 1 |
| `DW03_lfsr_updn` | `updn = 1` steps forwards, 0 backwards (the exact inverse). `tercnt`: up, on `{1, 0...0}` (whose successor is 0); down, on 0 |

### Binary counters

`DW03_bictr_dcnto`: as `DW03_bictr_scnto` with an input `count_to`
(`tercnt = count == count_to`, no stop or wrap). `DW03_bictr_decode`:
`count_dec = 1 << count`, `tercnt` as `DW03_updn_ctr` (all ones up, zero
down). Polarities as `DW03_updn_ctr`.

### Arbiters

| item | this library |
|---|---|
| effective requests | `enable ? request & ~mask : 0` (`mask = 1` masks; `enable = 0` also releases locks) |
| owner | the requester granted by the previous decision (a park is not an owner) |
| `lock` | the owner's `lock` bit high: the owner keeps the grant whatever the requests or masks; `locked = 1` |
| `DW_arb_sp` | lowest index wins |
| `DW_arb_dp` | lowest `prior` value wins (`prior[i*ceil(log2 n) +: ceil(log2 n)]`), ties to the lowest index |
| `DW_arb_2t` | lowest `prior` value (`p_width` bits each) first, then round robin among the tied requesters: the first after the last granted index |
| `DW_arb_fcfs` | the owner keeps the grant while its effective request is high in the current cycle (it need not have stayed high without a break, e.g. a locked owner whose request dropped and rose again); otherwise the oldest request wins. Age starts when the effective request rises; same-cycle arrivals ordered by index (lowest first); a dropped or masked request loses its place |
| `DW_arb_rr` | the first effective request after the last granted index wins; the pointer starts at n-1 (so requester 0 goes first) and moves on every grant |
| parking | no grant: `park_mode = 1` -> `grant = 1 << park_index`, `parked = 1`, `granted = 0`; `park_mode = 0` -> `grant = 0` |
| `grant_index` | binary index of `grant` (granted or parked), 0 otherwise. `DW_arb_rr.index_mode` as chisel-chipware describes it: 0/1 position+1 (0 for none; mode 0's port is `ceil(log2 n)` bits so n wraps to 0), 2 position (0 for none), 3 position (all ones for none). Port width `ceil(log2(n + index_mode % 2))`, from the template comment |
| `output_mode` | 1: outputs are registers holding the decision of the last clock edge. 0: outputs are the current decision (combinational) |
| reset | `rst_n` async and `init_n` sync, both active low: no owner, round-robin pointer to n-1, FCFS ages cleared; registered outputs take the no-request decision (parked when `park_mode = 1`) |

ChipWare: `CW_arbiter_rr`'s `grant_index` width follows chisel-chipware
(`index_mode == 1 ? ceil(log2(n+1)) : ceil(log2 n)`), which differs from the
DW template for `index_mode = 3`; the wrapper truncates. `CW_arbiter_sp` and
`_fcfs` tie `init_n = enable = 1`.

## Verification

| block | spec check | PROVEN means |
|---|---|---|
| `DW_crc_p` | SAT against the bit-serial checker `DW_crc_p_chk`, plus 500 vectors from the Python model, including the catalogue check value of "123456789" for every catalogued configuration | SAT over all inputs (all 11 configurations, up to 72-bit data and CRC-32) |
| `DW_crc_s` | 20,000-cycle random comparison with `DW_crc_s_ref`, plus a Python-model sequence: absorb, drain, enable-low, load, record check; catalogue check values for CRC-16/IBM-3740 and CRC-32/ISO-HDLC | (SIM_PASS) |
| `DW04_par_gen` | SAT | all inputs |
| `DW_ecc` | SAT, `DW_ecc_chk`: generated check bits against an independently computed extended Hamming code; for every data word and every single and double error position: no error / every single error corrected (data or check bit, `correct_n` respected) / every double error flagged multiple; syndrome pinned | all inputs, all single and double errors (widths 8, 16, 32, 64) |
| `DW_8b10b_enc` | Python 802.3 tables (self-checked: disparity in {0, +-2}, run length <= 5 within and across code-groups, comma only in K28.1/.5/.7, one-to-one) turned into a Verilog lookup reference; 20,000-cycle random comparison; exhaustive enumeration; 20,000-cycle encoder-to-decoder round trip | bytes <= 2: both disparities x every `(k_char, data_in)` combination, compared after both the disparity-setting and the encoding cycle |
| `DW_8b10b_dec` | same tables, random comparison, exhaustive enumeration | bytes <= 2: both disparities x every `data_in` value |
| `DW_8b10b_unbal` | exhaustive against the Python encoder | all 512 inputs |
| `DW03_lfsr_load` | random comparison with the tap-list reference; every RTL tap mask (widths 1-50) primitive in GF(2); simulated maximal period from reset (width <= 16) | (SIM_PASS) |
| other LFSR, binary counters, arbiters | 20,000-cycle (arbiters 40,000) random comparison with `code_ref.v` models written differently (tap lists, arrival timestamps, integer loops) | (SIM_PASS) |

The CRC Python model is two independent models: a bit-serial one of this
library's parameter semantics, and the textbook byte-wise catalogue model.
Both reproduce the catalogue check values (CRC-8/SMBUS 0xF4,
CRC-16/IBM-3740 0x29B1, XMODEM 0x31C3, GENIBUS 0xD64E, KERMIT 0x2189,
ARC 0xBB3D, CRC-32/ISO-HDLC 0xCBF43926, CRC-32/BZIP2 0xFC891918).

Netlist checks (both libraries, RTL vs netlist) are the regression's usual
ones.

Planted bugs (`tests/controls.d/code.yaml`): 11, all caught by the spec
checks (3 by SAT counterexample, 8 by simulation mismatch).

## Results (`results/agents/fam_code/summary.md`)

`flow/regress.py --only <this family> -j 6`: **206/206 jobs passed** (18 DW
blocks at 63 configurations, spec + SKY130 HD + Nangate45, plus 17 ChipWare
wrapper smoke jobs on SKY130 HD).

| check | count |
|---|---|
| spec PROVEN (SAT, or exhaustive enumeration as described above) | 26 |
| spec SIM_PASS | 37 |
| netlist PASS (formal equivalence, complete) | 97 DW + 15 CW |
| netlist BOUNDED(8) + gate-level simulation: induction does not close for `DW_crc_s` (drain register/counter), `DW_arb_rr`, `DW_arb_2t`, `DW_arb_fcfs` (pointer / age state with unreachable values) and their CW wrappers | 26 DW + 2 CW |
| netlist TIMEOUT + gate-level simulation: `DW_crc_p` 72x16 CRC-16/ARC (both libraries), `DW_ecc` 64/8 (SKY130 HD): the 300 s SAT budget | 3 |

## Not implemented

- Nothing in scope was skipped for lack of a public template: every name
  asked for has one, except `DW_par_gen`, whose DesignWare name is
  `DW04_par_gen`.
- Vendor-specific behaviour that public material does not define is not
  attempted (see the tables above); in particular the real `crc_cfg` /
  `bit_order` encodings, the real SECDED matrix and the arbiters' timing are
  likely to differ.
- `op_iso_mode` (8b/10b) is accepted and ignored, as `verif_en` elsewhere.
- **`CW_arbiter_2t` is not provided.** Its public priority port is named
  `priority`, a SystemVerilog keyword. A wrapper with the escaped identifier
  `\priority ` elaborates, but circt-abc's netlist export renames the port
  to `priority_0`, so the netlist's interface no longer matches the RTL
  (the equivalence check cannot pair the ports), and `flow/tb.py` cannot
  declare a signal of that name for simulation. Shipping it unverified was
  not an option.
