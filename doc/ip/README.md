# IP reference

One page per block: 173 DesignWare-compatible blocks, 16 native ChipWare blocks and 130 generated ChipWare wrappers. Each page gives the function, every parameter and port, the library-defined behaviour, the implementation and the verification evidence; the family pages hold the shared rules and the sources.

**Not yet regressed** (46 blocks, marked ◇): added after the 2026-10-27 regression run; elaboration-checked only. See [status](../status.md).

Adding a block: [rules](../adding-blocks.md). Generated parts of this directory (wrapper pages, this index): `python3 doc/gen_ip_docs.py`.

## By family

### Original set: arithmetic, comparators, shifters, encoders, Gray code, counters, FIFO, RAM

[Family page](../compatibility.md) · 37 blocks

| Block | Function | ChipWare |
|---|---|---|
| [CW_sum](CW_sum.md) | vector adder of nI words with selectable sign extension | none |
| [DW01_absval](DW01_absval.md) | two's complement absolute value | [CW_absval](CW_absval.md) |
| [DW01_add](DW01_add.md) | adder with carry in/out | [CW_add](CW_add.md) |
| [DW01_addsub](DW01_addsub.md) | adder/subtractor with carry/borrow in and out | [CW_addsub](CW_addsub.md) |
| [DW01_ash](DW01_ash.md) | arithmetic shifter with signed shift amount | [CW_ash](CW_ash.md) |
| [DW01_bsh](DW01_bsh.md) | barrel shifter (rotate left) | [CW_bsh](CW_bsh.md) |
| [DW01_cmp2](DW01_cmp2.md) | two-function comparator (LT/GE or LE/GT) | none (no `CW_cmp2` is publicly listed, so none is provided) |
| [DW01_cmp6](DW01_cmp6.md) | six-function comparator | [CW_cmp6](CW_cmp6.md) |
| [DW01_csa](DW01_csa.md) | carry-save adder (3:2 compressor row) | [CW_csa](CW_csa.md) |
| [DW01_dec](DW01_dec.md) | decrementer | [CW_dec](CW_dec.md) |
| [DW01_decode](DW01_decode.md) | binary to one-hot decoder | [CW_decode](CW_decode.md) |
| [DW01_inc](DW01_inc.md) | incrementer | [CW_inc](CW_inc.md) |
| [DW01_incdec](DW01_incdec.md) | incrementer/decrementer | [CW_incdec](CW_incdec.md) |
| [DW01_mux_any](DW01_mux_any.md) | universal multiplexer | [CW_mux_any](CW_mux_any.md) |
| [DW01_prienc](DW01_prienc.md) | priority encoder (most significant 1) | [CW_prienc](CW_prienc.md) |
| [DW01_satrnd](DW01_satrnd.md) | arithmetic saturation and rounding | [CW_satrnd](CW_satrnd.md) |
| [DW01_sub](DW01_sub.md) | subtractor with borrow in/out | [CW_sub](CW_sub.md) |
| [DW02_mac](DW02_mac.md) | multiplier-accumulator | [CW_mac](CW_mac.md) |
| [DW02_mult](DW02_mult.md) | multiplier (unsigned or two's complement) | [CW_mult](CW_mult.md) |
| [DW02_multp](DW02_multp.md) | partial-product multiplier (carry-save output pair) | [CW_multp](CW_multp.md) |
| [DW02_sum](DW02_sum.md) | vector adder (sum of num_inputs words) | none |
| [DW02_tree](DW02_tree.md) | Wallace-tree compressor to a carry-save pair | [CW_tree](CW_tree.md) |
| [DW03_bictr_scnto](DW03_bictr_scnto.md) | up/down counter with static count-to flag | [CW_bictr_scnto](CW_bictr_scnto.md) |
| [DW03_updn_ctr](DW03_updn_ctr.md) | up/down counter with load and terminal count | [CW_updn_ctr](CW_updn_ctr.md) |
| [DW_bin2gray](DW_bin2gray.md) | binary to Gray code converter | [CW_bin2gray](CW_bin2gray.md) |
| [DW_cntr_gray](DW_cntr_gray.md) | Gray-code counter with init and load | [CW_cntr_gray](CW_cntr_gray.md) |
| [DW_div](DW_div.md) | combinational integer divider with remainder or modulus | [CW_div](CW_div.md) |
| [DW_fifo_s1_sf](DW_fifo_s1_sf.md) | single-clock FIFO with static flags and flip-flop memory | [CW_fifo_s1_sf](CW_fifo_s1_sf.md) |
| [DW_gray2bin](DW_gray2bin.md) | Gray code to binary converter | [CW_gray2bin](CW_gray2bin.md) |
| [DW_inc_gray](DW_inc_gray.md) | Gray code incrementer | [CW_inc_gray](CW_inc_gray.md) |
| [DW_lzd](DW_lzd.md) | leading-zero detector (count and one-hot) | [CW_lzd](CW_lzd.md) |
| [DW_minmax](DW_minmax.md) | minimum/maximum of num_inputs words with index | [CW_minmax](CW_minmax.md) |
| [DW_ram_r_w_s_dff](DW_ram_r_w_s_dff.md) | flip-flop RAM, synchronous write, asynchronous read | [CW_ram_r_w_s_dff](CW_ram_r_w_s_dff.md) |
| [DW_rash](DW_rash.md) | arithmetic shifter, right-shift oriented | [CW_rash](CW_rash.md) |
| [DW_sqrt](DW_sqrt.md) | combinational integer square root | [CW_sqrt](CW_sqrt.md) |
| [DW_square](DW_square.md) | squarer | [CW_square](CW_square.md) |
| [DW_thermdec](DW_thermdec.md) | binary to thermometer decoder with enable | [CW_thermdec](CW_thermdec.md) |

### Datapath: multi-cycle and pipelined arithmetic, shifters, normalization

[Family page](../families/dp.md) · 46 blocks

| Block | Function | ChipWare |
|---|---|---|
| [CW_add_seq](CW_add_seq.md) ◇ | multi-cycle (sequential) unsigned adder with start/hold/complete handshake | none |
| [CW_ashiftr](CW_ashiftr.md) | arithmetic shift right, sign fill | none |
| [CW_binenc](CW_binenc.md) | binary encoder with error flag | none |
| [CW_div_sat](CW_div_sat.md) ◇ | integer divider with saturated quotient | none |
| [CW_lshiftl](CW_lshiftl.md) | logical shift left, zero fill | none |
| [CW_lshiftr](CW_lshiftr.md) | logical shift right, zero fill | none |
| [CW_lzcount](CW_lzcount.md) | leading-zero counter with all-zero flag | none |
| [CW_mult_n_stage](CW_mult_n_stage.md) | pipelined multiplier with a stage-count parameter | none |
| [CW_multadd](CW_multadd.md) ◇ | multiply-add with separate operand and result widths | none |
| [CW_rotatel](CW_rotatel.md) | rotate left | none |
| [CW_rotater](CW_rotater.md) | rotate right | none |
| [CW_shiftdir](CW_shiftdir.md) | three-function shifter: logical left, logical right, arithmetic right | none |
| [CW_sub_seq](CW_sub_seq.md) ◇ | multi-cycle (sequential) unsigned subtractor with start/hold/complete handshake | none |
| [DW01_binenc](DW01_binenc.md) | binary encoder: position of the least significant 1 | [CW_binenc](CW_binenc.md) (native, adds `ERR`; not a generated wrapper) |
| [DW02_mult_2_stage](DW02_mult_2_stage.md) | 2-stage pipelined multiplier (combinational multiplier plus 1 output register) | none |
| [DW02_mult_3_stage](DW02_mult_3_stage.md) | 3-stage pipelined multiplier (combinational multiplier plus 2 output registers) | none |
| [DW02_mult_4_stage](DW02_mult_4_stage.md) | 4-stage pipelined multiplier (combinational multiplier plus 3 output registers) | none |
| [DW02_mult_5_stage](DW02_mult_5_stage.md) | 5-stage pipelined multiplier (combinational multiplier plus 4 output registers) | none |
| [DW02_mult_6_stage](DW02_mult_6_stage.md) | 6-stage pipelined multiplier (combinational multiplier plus 5 output registers) | none |
| [DW02_prod_sum](DW02_prod_sum.md) | sum of products | [CW_prod_sum](CW_prod_sum.md) |
| [DW02_prod_sum1](DW02_prod_sum1.md) | multiply and add | none |
| [DW04_shad_reg](DW04_shad_reg.md) ◇ | system register with optional scannable shadow register | [CW_shad_reg](CW_shad_reg.md) |
| [DW_addsub_dx](DW_addsub_dx.md) | duplex adder/subtractor with saturation and averaging | [CW_addsub_dx](CW_addsub_dx.md) |
| [DW_cmp_dx](DW_cmp_dx.md) | duplex comparator | [CW_cmp_dx](CW_cmp_dx.md) |
| [DW_decode_en](DW_decode_en.md) | binary decoder with enable | [CW_decode_en](CW_decode_en.md) |
| [DW_div_pipe](DW_div_pipe.md) | stallable pipelined divider | [CW_div_pipe](CW_div_pipe.md) |
| [DW_div_seq](DW_div_seq.md) | sequential (multi-cycle) divider | [CW_div_seq](CW_div_seq.md) |
| [DW_lbsh](DW_lbsh.md) | barrel shifter (rotator), preferred direction left | [CW_lbsh](CW_lbsh.md) |
| [DW_lod](DW_lod.md) | leading-one detector | [CW_lod](CW_lod.md) |
| [DW_lsd](DW_lsd.md) | leading-signs detector | [CW_lsd](CW_lsd.md) |
| [DW_lza](DW_lza.md) | leading-zero anticipator for a − b | [CW_lza](CW_lza.md) |
| [DW_mult_dx](DW_mult_dx.md) | duplex multiplier | [CW_mult_dx](CW_mult_dx.md) |
| [DW_mult_pipe](DW_mult_pipe.md) | stallable pipelined multiplier | [CW_mult_pipe](CW_mult_pipe.md) |
| [DW_mult_seq](DW_mult_seq.md) | sequential (multi-cycle) multiplier | [CW_mult_seq](CW_mult_seq.md) |
| [DW_norm](DW_norm.md) | normalization of a fractional input | [CW_norm](CW_norm.md) |
| [DW_norm_rnd](DW_norm_rnd.md) | normalization and rounding | none (no CW_norm_rnd is listed in the ChipWare tables) |
| [DW_pl_reg](DW_pl_reg.md) ◇ | pipeline register with a per-stage enable | [CW_pl_reg](CW_pl_reg.md) |
| [DW_pricod](DW_pricod.md) | priority coder | [CW_pricod](CW_pricod.md) |
| [DW_prod_sum_pipe](DW_prod_sum_pipe.md) | stallable pipelined sum of products | [CW_prod_sum_pipe](CW_prod_sum_pipe.md) |
| [DW_rbsh](DW_rbsh.md) | barrel shifter (rotator), preferred direction right | [CW_rbsh](CW_rbsh.md) |
| [DW_shifter](DW_shifter.md) | combined arithmetic and barrel shifter | [CW_shifter](CW_shifter.md) |
| [DW_sla](DW_sla.md) | arithmetic shifter, preferred direction left | [CW_sla](CW_sla.md) |
| [DW_sqrt_pipe](DW_sqrt_pipe.md) | stallable pipelined integer square root | [CW_sqrt_pipe](CW_sqrt_pipe.md) |
| [DW_sqrt_seq](DW_sqrt_seq.md) | sequential (multi-cycle) integer square root | [CW_sqrt_seq](CW_sqrt_seq.md) |
| [DW_squarep](DW_squarep.md) | partial-product squarer | [CW_squarep](CW_squarep.md) |
| [DW_sra](DW_sra.md) | arithmetic shifter, preferred direction right | [CW_sra](CW_sra.md) |

### Floating point

[Family page](../families/fp.md) · 24 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_fp_add](DW_fp_add.md) | IEEE 754 floating-point adder | [CW_fp_add](CW_fp_add.md) |
| [DW_fp_addsub](DW_fp_addsub.md) | IEEE 754 floating-point adder/subtractor | [CW_fp_addsub](CW_fp_addsub.md) |
| [DW_fp_cmp](DW_fp_cmp.md) | IEEE 754 floating-point comparator with min/max outputs | [CW_fp_cmp](CW_fp_cmp.md) |
| [DW_fp_div](DW_fp_div.md) | IEEE 754 floating-point divider | [CW_fp_div](CW_fp_div.md) |
| [DW_fp_div_seq](DW_fp_div_seq.md) | multi-cycle IEEE 754 floating-point divider | [CW_fp_div_seq](CW_fp_div_seq.md) |
| [DW_fp_dp2](DW_fp_dp2.md) | fused IEEE 754 two-term dot product | none |
| [DW_fp_dp3](DW_fp_dp3.md) | fused IEEE 754 3-term dot product | none |
| [DW_fp_dp4](DW_fp_dp4.md) | fused IEEE 754 4-term dot product | none |
| [DW_fp_exp](DW_fp_exp.md) | IEEE 754 natural exponential, faithfully rounded | [CW_fp_exp](CW_fp_exp.md) |
| [DW_fp_exp2](DW_fp_exp2.md) | IEEE 754 base-2 exponential, faithfully rounded | [CW_fp_exp2](CW_fp_exp2.md) |
| [DW_fp_flt2i](DW_fp_flt2i.md) | IEEE 754 float to two's complement integer converter | [CW_fp_flt2i](CW_fp_flt2i.md) |
| [DW_fp_i2flt](DW_fp_i2flt.md) | integer to IEEE 754 float converter | [CW_fp_i2flt](CW_fp_i2flt.md) |
| [DW_fp_invsqrt](DW_fp_invsqrt.md) | IEEE 754 reciprocal square root, z = 1 / sqrt(a) | none |
| [DW_fp_ln](DW_fp_ln.md) ◇ | IEEE 754 natural logarithm, z = ln(a), faithfully rounded | [CW_fp_ln](CW_fp_ln.md) |
| [DW_fp_log2](DW_fp_log2.md) ◇ | IEEE 754 base-2 logarithm, z = log2(a), faithfully rounded | [CW_fp_log2](CW_fp_log2.md) |
| [DW_fp_mac](DW_fp_mac.md) | IEEE 754 fused multiply-add, z = a * b + c | [CW_fp_mac](CW_fp_mac.md) |
| [DW_fp_mult](DW_fp_mult.md) | IEEE 754 floating-point multiplier, z = a * b | [CW_fp_mult](CW_fp_mult.md) |
| [DW_fp_recip](DW_fp_recip.md) | IEEE 754 floating-point reciprocal, z = 1 / a | [CW_fp_recip](CW_fp_recip.md) |
| [DW_fp_sincos](DW_fp_sincos.md) ◇ | IEEE 754 sine / cosine, faithfully rounded | [CW_fp_sincos](CW_fp_sincos.md) |
| [DW_fp_sqrt](DW_fp_sqrt.md) | IEEE 754 floating-point square root, z = sqrt(a) | [CW_fp_sqrt](CW_fp_sqrt.md) |
| [DW_fp_square](DW_fp_square.md) | IEEE 754 floating-point square, z = a * a | none |
| [DW_fp_sub](DW_fp_sub.md) | IEEE 754 floating-point subtractor, z = a - b | [CW_fp_sub](CW_fp_sub.md) |
| [DW_fp_sum3](DW_fp_sum3.md) | IEEE 754 fused three-operand adder, z = a + b + c | none |
| [DW_fp_sum4](DW_fp_sum4.md) | IEEE 754 fused four-operand adder, z = a + b + c + d | none |

### Fixed-point math

[Family page](../families/fxp.md) · 5 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_exp2](DW_exp2.md) | fixed-point base-2 exponential z = 2^a | [CW_exp2](CW_exp2.md) |
| [DW_inv_sqrt](DW_inv_sqrt.md) | fixed-point reciprocal square root b = 1/sqrt(a) with range flag | none (chisel-chipware lists no fixed-point inverse square root) |
| [DW_ln](DW_ln.md) | fixed-point ln of a normalized input | none (chisel-chipware lists no fixed-point log2, ln or inverse square root) |
| [DW_log2](DW_log2.md) | fixed-point log2 of a normalized input | none (chisel-chipware lists no fixed-point log2, ln or inverse square root) |
| [DW_sincos](DW_sincos.md) ◇ | fixed-point sine / cosine | [CW_sincos](CW_sincos.md) |

### Memories, FIFOs, stacks, clock-domain crossing

[Family page](../families/mem.md) · 29 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_asymdata_inbuf](DW_asymdata_inbuf.md) ◇ | asymmetric FIFO input buffer (packs narrow pushes into one word) | [CW_asymdata_inbuf](CW_asymdata_inbuf.md) |
| [DW_asymdata_outbuf](DW_asymdata_outbuf.md) ◇ | asymmetric FIFO output buffer (unpacks one word into narrow pops) | [CW_asymdata_outbuf](CW_asymdata_outbuf.md) |
| [DW_asymfifo_s1_df](DW_asymfifo_s1_df.md) ◇ | single-clock asymmetric-width FIFO with dynamic flags and FF memory | [CW_asymfifo_s1_df](CW_asymfifo_s1_df.md) |
| [DW_asymfifo_s1_sf](DW_asymfifo_s1_sf.md) | single-clock asymmetric-width FIFO with static flags and FF memory | [CW_asymfifo_s1_sf](CW_asymfifo_s1_sf.md) |
| [DW_asymfifoctl_s1_df](DW_asymfifoctl_s1_df.md) ◇ | single-clock asymmetric-width FIFO controller, dynamic flags | [CW_asymfifoctl_s1_df](CW_asymfifoctl_s1_df.md) |
| [DW_asymfifoctl_s1_sf](DW_asymfifoctl_s1_sf.md) | single-clock asymmetric-width FIFO controller, static flags | [CW_asymfifoctl_s1_sf](CW_asymfifoctl_s1_sf.md) |
| [DW_data_qsync_hl](DW_data_qsync_hl.md) ◇ | quasi-synchronous data-bus transfer, fast source to slow destination | none |
| [DW_data_qsync_lh](DW_data_qsync_lh.md) ◇ | quasi-synchronous data-bus transfer, slow source to fast destination | none |
| [DW_data_sync](DW_data_sync.md) | data-bus synchronizer with acknowledge and optional pending word | none |
| [DW_data_sync_1c](DW_data_sync_1c.md) ◇ | filtered single-clock data-bus synchronizer with skew measurement | [CW_data_sync_1c](CW_data_sync_1c.md) |
| [DW_data_sync_na](DW_data_sync_na.md) | data-bus synchronizer without acknowledge | none |
| [DW_fifo_s1_df](DW_fifo_s1_df.md) | single-clock FIFO with dynamic flags and FF memory | [CW_fifo_s1_df](CW_fifo_s1_df.md) |
| [DW_fifo_s2_sf](DW_fifo_s2_sf.md) | dual-clock FIFO with static flags and FF memory | [CW_fifo_s2_sf](CW_fifo_s2_sf.md) |
| [DW_fifoctl_s1_df](DW_fifoctl_s1_df.md) | single-clock FIFO controller with dynamic flags | [CW_fifoctl_s1_df](CW_fifoctl_s1_df.md) |
| [DW_fifoctl_s1_sf](DW_fifoctl_s1_sf.md) | single-clock FIFO controller with static flags | [CW_fifoctl_s1_sf](CW_fifoctl_s1_sf.md) |
| [DW_fifoctl_s2_sf](DW_fifoctl_s2_sf.md) | dual-clock FIFO controller, static flags, Gray-coded pointers | [CW_fifoctl_s2_sf](CW_fifoctl_s2_sf.md) |
| [DW_gray_sync](DW_gray_sync.md) | counter carried across clock domains as a Gray code | [CW_gray_sync](CW_gray_sync.md) |
| [DW_pulse_sync](DW_pulse_sync.md) | toggle-based event (pulse) synchronizer | [CW_pulse_sync](CW_pulse_sync.md) |
| [DW_pulseack_sync](DW_pulseack_sync.md) | event synchronizer with acknowledge | none |
| [DW_ram_2r_2w_s_dff](DW_ram_2r_2w_s_dff.md) ◇ | flip-flop register file, two synchronous write ports, two asynchronous read ports | none |
| [DW_ram_2r_w_a_dff](DW_ram_2r_w_a_dff.md) | flip-flop RAM, strobed (asynchronous) write, two asynchronous read ports | [CW_ram_2r_w_a_dff](CW_ram_2r_w_a_dff.md) |
| [DW_ram_2r_w_s_dff](DW_ram_2r_w_s_dff.md) | flip-flop RAM, synchronous write port, two asynchronous read ports | [CW_ram_2r_w_s_dff](CW_ram_2r_w_s_dff.md) |
| [DW_ram_r_w_a_dff](DW_ram_r_w_a_dff.md) | flip-flop RAM, strobed (asynchronous) write, separate read and write addresses | [CW_ram_r_w_a_dff](CW_ram_r_w_a_dff.md) |
| [DW_ram_rw_a_dff](DW_ram_rw_a_dff.md) | flip-flop RAM, strobed (asynchronous) write, one shared address | [CW_ram_rw_a_dff](CW_ram_rw_a_dff.md) |
| [DW_ram_rw_s_dff](DW_ram_rw_s_dff.md) | flip-flop RAM, one shared address, synchronous write, asynchronous read | [CW_ram_rw_s_dff](CW_ram_rw_s_dff.md) |
| [DW_reset_sync](DW_reset_sync.md) | coordinated clear of two clock domains | [CW_reset_sync](CW_reset_sync.md) |
| [DW_stack](DW_stack.md) | single-clock stack (LIFO) with a flip-flop memory | [CW_stack](CW_stack.md) |
| [DW_stackctl](DW_stackctl.md) | single-clock stack (LIFO) controller | [CW_stackctl](CW_stackctl.md) |
| [DW_sync](DW_sync.md) | multi-bit synchronizer with optional scan register | [CW_sync](CW_sync.md) |

### CRC, LFSR, parity/ECC, 8b/10b, arbiters, counters

[Family page](../families/code.md) · 20 blocks

| Block | Function | ChipWare |
|---|---|---|
| [CW_arbiter_fcfs](CW_arbiter_fcfs.md) | arbiter, first come first served (ChipWare interface) | none |
| [CW_arbiter_sp](CW_arbiter_sp.md) | arbiter, static priority (ChipWare interface) | none |
| [DW03_bictr_dcnto](DW03_bictr_dcnto.md) | binary up/down counter with dynamic count-to | [CW_bictr_dcnto](CW_bictr_dcnto.md) |
| [DW03_bictr_decode](DW03_bictr_decode.md) | binary up/down counter with one-hot decoded output | [CW_bictr_decode](CW_bictr_decode.md) |
| [DW03_lfsr_dcnto](DW03_lfsr_dcnto.md) | LFSR counter with dynamic count-to | [CW_lfsr_dcnto](CW_lfsr_dcnto.md) |
| [DW03_lfsr_load](DW03_lfsr_load.md) | LFSR counter with parallel load | [CW_lfsr_load](CW_lfsr_load.md) |
| [DW03_lfsr_scnto](DW03_lfsr_scnto.md) | LFSR counter with static count-to | [CW_lfsr_scnto](CW_lfsr_scnto.md) |
| [DW03_lfsr_updn](DW03_lfsr_updn.md) | LFSR up/down counter | [CW_lfsr_updn](CW_lfsr_updn.md) |
| [DW04_par_gen](DW04_par_gen.md) | parity generator/checker | [CW_par_gen](CW_par_gen.md) |
| [DW_8b10b_dec](DW_8b10b_dec.md) | 8b/10b decoder with code and disparity errors | [CW_8b10b_dec](CW_8b10b_dec.md) |
| [DW_8b10b_enc](DW_8b10b_enc.md) | 8b/10b encoder, 1-16 bytes per clock | [CW_8b10b_enc](CW_8b10b_enc.md) |
| [DW_8b10b_unbal](DW_8b10b_unbal.md) | 8b/10b unbalanced-character predictor | [CW_8b10b_unbal](CW_8b10b_unbal.md) |
| [DW_arb_2t](DW_arb_2t.md) | two-tier arbiter, priority then round robin | none |
| [DW_arb_dp](DW_arb_dp.md) | arbiter, dynamic priority | [CW_arbiter_dp](CW_arbiter_dp.md) |
| [DW_arb_fcfs](DW_arb_fcfs.md) | arbiter, first come first served | [CW_arbiter_fcfs](CW_arbiter_fcfs.md) |
| [DW_arb_rr](DW_arb_rr.md) | round-robin arbiter | [CW_arbiter_rr](CW_arbiter_rr.md) |
| [DW_arb_sp](DW_arb_sp.md) | arbiter, static priority | [CW_arbiter_sp](CW_arbiter_sp.md) |
| [DW_crc_p](DW_crc_p.md) | parallel (combinational) CRC generator/checker | [CW_crc_p](CW_crc_p.md) |
| [DW_crc_s](DW_crc_s.md) | clocked CRC generator/checker with drain | [CW_crc_s](CW_crc_s.md) |
| [DW_ecc](DW_ecc.md) | SECDED error generation, checking and correction | [CW_ecc](CW_ecc.md) |

### Low power: pipeline management, managed pipelines, counters, FIFO

[Family page](../families/lp.md) · 13 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_lp_cntr_up_df](DW_lp_cntr_up_df.md) ◇ | loadable up counter with dynamic terminal-count flag | none |
| [DW_lp_cntr_updn_df](DW_lp_cntr_updn_df.md) ◇ | loadable up/down counter with dynamic terminal-count flag | none |
| [DW_lp_fifo_1c_df](DW_lp_fifo_1c_df.md) ◇ | single-clock FIFO with dynamic, event-driven flags | none |
| [DW_lp_pipe_mgr](DW_lp_pipe_mgr.md) ◇ | pipeline manager with bubble collapsing and per-stage enables | none |
| [DW_lp_piped_div](DW_lp_piped_div.md) ◇ | managed pipelined divider | none |
| [DW_lp_piped_fp_add](DW_lp_piped_fp_add.md) ◇ | managed pipelined floating-point adder | none |
| [DW_lp_piped_fp_div](DW_lp_piped_fp_div.md) ◇ | managed pipelined floating-point divider | none |
| [DW_lp_piped_fp_mult](DW_lp_piped_fp_mult.md) ◇ | managed pipelined floating-point multiplier | none |
| [DW_lp_piped_fp_sum3](DW_lp_piped_fp_sum3.md) ◇ | managed pipelined three-operand floating-point adder | none |
| [DW_lp_piped_mult](DW_lp_piped_mult.md) ◇ | managed pipelined multiplier | none |
| [DW_lp_piped_prod_sum](DW_lp_piped_prod_sum.md) ◇ | managed pipelined sum of products | none |
| [DW_lp_piped_sqrt](DW_lp_piped_sqrt.md) ◇ | managed pipelined integer square root | none |
| [DW_piped_mac](DW_piped_mac.md) ◇ | pipelined multiply-accumulate with pipeline management | none |

### JTAG: TAP controllers, boundary-scan cells

[Family page](../families/jtag.md) · 11 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_bc_1](DW_bc_1.md) ◇ | IEEE 1149.1 BC_1 general boundary-scan cell | [CW_bc_1](CW_bc_1.md) |
| [DW_bc_10](DW_bc_10.md) ◇ | IEEE 1149.1 BC_10 output cell observing the pin | [CW_bc_10](CW_bc_10.md) |
| [DW_bc_2](DW_bc_2.md) ◇ | IEEE 1149.1 BC_2 output/control cell capturing its own output | [CW_bc_2](CW_bc_2.md) |
| [DW_bc_3](DW_bc_3.md) ◇ | IEEE 1149.1 BC_3 input cell without update stage | [CW_bc_3](CW_bc_3.md) |
| [DW_bc_4](DW_bc_4.md) ◇ | IEEE 1149.1 BC_4 observe-only input cell | [CW_bc_4](CW_bc_4.md) |
| [DW_bc_5](DW_bc_5.md) ◇ | IEEE 1149.1 BC_5 combined input/control cell | [CW_bc_5](CW_bc_5.md) |
| [DW_bc_7](DW_bc_7.md) ◇ | IEEE 1149.1 BC_7 bidirectional cell | [CW_bc_7](CW_bc_7.md) |
| [DW_bc_8](DW_bc_8.md) ◇ | IEEE 1149.1 BC_8 bidirectional cell observing the pin | [CW_bc_8](CW_bc_8.md) |
| [DW_bc_9](DW_bc_9.md) ◇ | IEEE 1149.1 BC_9 output cell with capture choice | [CW_bc_9](CW_bc_9.md) |
| [DW_tap](DW_tap.md) ◇ | IEEE 1149.1 TAP controller with instruction, bypass and optional identification registers | [CW_tap](CW_tap.md) (wrapper; no `tst_mode` parameter) |
| [DW_tap_uc](DW_tap_uc.md) ◇ | IEEE 1149.1 TAP controller with user-programmable identification register | none (CW_tap_uc is not provided: the ChipWare table gives `sentinel_val` as width−2 bits, the DW template width−1, which has no bits at the legal width 2) |

### FIR and IIR filters

[Family page](../families/filt.md) · 4 blocks

| Block | Function | ChipWare |
|---|---|---|
| [DW_fir](DW_fir.md) ◇ | direct-form FIR filter with serially loaded coefficients | [CW_fir](CW_fir.md) |
| [DW_fir_seq](DW_fir_seq.md) ◇ | sequential FIR filter, one multiply-accumulate per cycle | [CW_fir_seq](CW_fir_seq.md) |
| [DW_iir_dc](DW_iir_dc.md) ◇ | second-order IIR filter with dynamic (port) coefficients | [CW_iir_dc](CW_iir_dc.md) |
| [DW_iir_sc](DW_iir_sc.md) ◇ | second-order IIR filter with constant (parameter) coefficients | [CW_iir_sc](CW_iir_sc.md) |

## ChipWare names

Generated wrappers, with the DesignWare block each one wraps. Native ChipWare blocks are listed under their family above.

| ChipWare | Wraps |
|---|---|
| [CW_8b10b_dec](CW_8b10b_dec.md) | [DW_8b10b_dec](DW_8b10b_dec.md) |
| [CW_8b10b_enc](CW_8b10b_enc.md) | [DW_8b10b_enc](DW_8b10b_enc.md) |
| [CW_8b10b_unbal](CW_8b10b_unbal.md) | [DW_8b10b_unbal](DW_8b10b_unbal.md) |
| [CW_absval](CW_absval.md) | [DW01_absval](DW01_absval.md) |
| [CW_add](CW_add.md) | [DW01_add](DW01_add.md) |
| [CW_addsub](CW_addsub.md) | [DW01_addsub](DW01_addsub.md) |
| [CW_addsub_dx](CW_addsub_dx.md) | [DW_addsub_dx](DW_addsub_dx.md) |
| [CW_arbiter_dp](CW_arbiter_dp.md) | [DW_arb_dp](DW_arb_dp.md) |
| [CW_arbiter_rr](CW_arbiter_rr.md) | [DW_arb_rr](DW_arb_rr.md) |
| [CW_ash](CW_ash.md) | [DW01_ash](DW01_ash.md) |
| [CW_asymdata_inbuf](CW_asymdata_inbuf.md) | [DW_asymdata_inbuf](DW_asymdata_inbuf.md) |
| [CW_asymdata_outbuf](CW_asymdata_outbuf.md) | [DW_asymdata_outbuf](DW_asymdata_outbuf.md) |
| [CW_asymfifo_s1_df](CW_asymfifo_s1_df.md) | [DW_asymfifo_s1_df](DW_asymfifo_s1_df.md) |
| [CW_asymfifo_s1_sf](CW_asymfifo_s1_sf.md) | [DW_asymfifo_s1_sf](DW_asymfifo_s1_sf.md) |
| [CW_asymfifoctl_s1_df](CW_asymfifoctl_s1_df.md) | [DW_asymfifoctl_s1_df](DW_asymfifoctl_s1_df.md) |
| [CW_asymfifoctl_s1_sf](CW_asymfifoctl_s1_sf.md) | [DW_asymfifoctl_s1_sf](DW_asymfifoctl_s1_sf.md) |
| [CW_bc_1](CW_bc_1.md) | [DW_bc_1](DW_bc_1.md) |
| [CW_bc_10](CW_bc_10.md) | [DW_bc_10](DW_bc_10.md) |
| [CW_bc_2](CW_bc_2.md) | [DW_bc_2](DW_bc_2.md) |
| [CW_bc_3](CW_bc_3.md) | [DW_bc_3](DW_bc_3.md) |
| [CW_bc_4](CW_bc_4.md) | [DW_bc_4](DW_bc_4.md) |
| [CW_bc_5](CW_bc_5.md) | [DW_bc_5](DW_bc_5.md) |
| [CW_bc_7](CW_bc_7.md) | [DW_bc_7](DW_bc_7.md) |
| [CW_bc_8](CW_bc_8.md) | [DW_bc_8](DW_bc_8.md) |
| [CW_bc_9](CW_bc_9.md) | [DW_bc_9](DW_bc_9.md) |
| [CW_bictr_dcnto](CW_bictr_dcnto.md) | [DW03_bictr_dcnto](DW03_bictr_dcnto.md) |
| [CW_bictr_decode](CW_bictr_decode.md) | [DW03_bictr_decode](DW03_bictr_decode.md) |
| [CW_bictr_scnto](CW_bictr_scnto.md) | [DW03_bictr_scnto](DW03_bictr_scnto.md) |
| [CW_bin2gray](CW_bin2gray.md) | [DW_bin2gray](DW_bin2gray.md) |
| [CW_bsh](CW_bsh.md) | [DW01_bsh](DW01_bsh.md) |
| [CW_cmp6](CW_cmp6.md) | [DW01_cmp6](DW01_cmp6.md) |
| [CW_cmp_dx](CW_cmp_dx.md) | [DW_cmp_dx](DW_cmp_dx.md) |
| [CW_cntr_gray](CW_cntr_gray.md) | [DW_cntr_gray](DW_cntr_gray.md) |
| [CW_crc_p](CW_crc_p.md) | [DW_crc_p](DW_crc_p.md) |
| [CW_crc_s](CW_crc_s.md) | [DW_crc_s](DW_crc_s.md) |
| [CW_csa](CW_csa.md) | [DW01_csa](DW01_csa.md) |
| [CW_data_sync_1c](CW_data_sync_1c.md) | [DW_data_sync_1c](DW_data_sync_1c.md) |
| [CW_dec](CW_dec.md) | [DW01_dec](DW01_dec.md) |
| [CW_decode](CW_decode.md) | [DW01_decode](DW01_decode.md) |
| [CW_decode_en](CW_decode_en.md) | [DW_decode_en](DW_decode_en.md) |
| [CW_div](CW_div.md) | [DW_div](DW_div.md) |
| [CW_div_pipe](CW_div_pipe.md) | [DW_div_pipe](DW_div_pipe.md) |
| [CW_div_seq](CW_div_seq.md) | [DW_div_seq](DW_div_seq.md) |
| [CW_ecc](CW_ecc.md) | [DW_ecc](DW_ecc.md) |
| [CW_exp2](CW_exp2.md) | [DW_exp2](DW_exp2.md) |
| [CW_fifo_s1_df](CW_fifo_s1_df.md) | [DW_fifo_s1_df](DW_fifo_s1_df.md) |
| [CW_fifo_s1_sf](CW_fifo_s1_sf.md) | [DW_fifo_s1_sf](DW_fifo_s1_sf.md) |
| [CW_fifo_s2_sf](CW_fifo_s2_sf.md) | [DW_fifo_s2_sf](DW_fifo_s2_sf.md) |
| [CW_fifoctl_s1_df](CW_fifoctl_s1_df.md) | [DW_fifoctl_s1_df](DW_fifoctl_s1_df.md) |
| [CW_fifoctl_s1_sf](CW_fifoctl_s1_sf.md) | [DW_fifoctl_s1_sf](DW_fifoctl_s1_sf.md) |
| [CW_fifoctl_s2_sf](CW_fifoctl_s2_sf.md) | [DW_fifoctl_s2_sf](DW_fifoctl_s2_sf.md) |
| [CW_fir](CW_fir.md) | [DW_fir](DW_fir.md) |
| [CW_fir_seq](CW_fir_seq.md) | [DW_fir_seq](DW_fir_seq.md) |
| [CW_fp_add](CW_fp_add.md) | [DW_fp_add](DW_fp_add.md) |
| [CW_fp_addsub](CW_fp_addsub.md) | [DW_fp_addsub](DW_fp_addsub.md) |
| [CW_fp_cmp](CW_fp_cmp.md) | [DW_fp_cmp](DW_fp_cmp.md) |
| [CW_fp_div](CW_fp_div.md) | [DW_fp_div](DW_fp_div.md) |
| [CW_fp_div_seq](CW_fp_div_seq.md) | [DW_fp_div_seq](DW_fp_div_seq.md) |
| [CW_fp_exp](CW_fp_exp.md) | [DW_fp_exp](DW_fp_exp.md) |
| [CW_fp_exp2](CW_fp_exp2.md) | [DW_fp_exp2](DW_fp_exp2.md) |
| [CW_fp_flt2i](CW_fp_flt2i.md) | [DW_fp_flt2i](DW_fp_flt2i.md) |
| [CW_fp_i2flt](CW_fp_i2flt.md) | [DW_fp_i2flt](DW_fp_i2flt.md) |
| [CW_fp_ln](CW_fp_ln.md) | [DW_fp_ln](DW_fp_ln.md) |
| [CW_fp_log2](CW_fp_log2.md) | [DW_fp_log2](DW_fp_log2.md) |
| [CW_fp_mac](CW_fp_mac.md) | [DW_fp_mac](DW_fp_mac.md) |
| [CW_fp_mult](CW_fp_mult.md) | [DW_fp_mult](DW_fp_mult.md) |
| [CW_fp_recip](CW_fp_recip.md) | [DW_fp_recip](DW_fp_recip.md) |
| [CW_fp_sincos](CW_fp_sincos.md) | [DW_fp_sincos](DW_fp_sincos.md) |
| [CW_fp_sqrt](CW_fp_sqrt.md) | [DW_fp_sqrt](DW_fp_sqrt.md) |
| [CW_fp_sub](CW_fp_sub.md) | [DW_fp_sub](DW_fp_sub.md) |
| [CW_gray2bin](CW_gray2bin.md) | [DW_gray2bin](DW_gray2bin.md) |
| [CW_gray_sync](CW_gray_sync.md) | [DW_gray_sync](DW_gray_sync.md) |
| [CW_iir_dc](CW_iir_dc.md) | [DW_iir_dc](DW_iir_dc.md) |
| [CW_iir_sc](CW_iir_sc.md) | [DW_iir_sc](DW_iir_sc.md) |
| [CW_inc](CW_inc.md) | [DW01_inc](DW01_inc.md) |
| [CW_inc_gray](CW_inc_gray.md) | [DW_inc_gray](DW_inc_gray.md) |
| [CW_incdec](CW_incdec.md) | [DW01_incdec](DW01_incdec.md) |
| [CW_lbsh](CW_lbsh.md) | [DW_lbsh](DW_lbsh.md) |
| [CW_lfsr_dcnto](CW_lfsr_dcnto.md) | [DW03_lfsr_dcnto](DW03_lfsr_dcnto.md) |
| [CW_lfsr_load](CW_lfsr_load.md) | [DW03_lfsr_load](DW03_lfsr_load.md) |
| [CW_lfsr_scnto](CW_lfsr_scnto.md) | [DW03_lfsr_scnto](DW03_lfsr_scnto.md) |
| [CW_lfsr_updn](CW_lfsr_updn.md) | [DW03_lfsr_updn](DW03_lfsr_updn.md) |
| [CW_lod](CW_lod.md) | [DW_lod](DW_lod.md) |
| [CW_lsd](CW_lsd.md) | [DW_lsd](DW_lsd.md) |
| [CW_lza](CW_lza.md) | [DW_lza](DW_lza.md) |
| [CW_lzd](CW_lzd.md) | [DW_lzd](DW_lzd.md) |
| [CW_mac](CW_mac.md) | [DW02_mac](DW02_mac.md) |
| [CW_minmax](CW_minmax.md) | [DW_minmax](DW_minmax.md) |
| [CW_mult](CW_mult.md) | [DW02_mult](DW02_mult.md) |
| [CW_mult_dx](CW_mult_dx.md) | [DW_mult_dx](DW_mult_dx.md) |
| [CW_mult_pipe](CW_mult_pipe.md) | [DW_mult_pipe](DW_mult_pipe.md) |
| [CW_mult_seq](CW_mult_seq.md) | [DW_mult_seq](DW_mult_seq.md) |
| [CW_multp](CW_multp.md) | [DW02_multp](DW02_multp.md) |
| [CW_mux_any](CW_mux_any.md) | [DW01_mux_any](DW01_mux_any.md) |
| [CW_norm](CW_norm.md) | [DW_norm](DW_norm.md) |
| [CW_par_gen](CW_par_gen.md) | [DW04_par_gen](DW04_par_gen.md) |
| [CW_pl_reg](CW_pl_reg.md) | [DW_pl_reg](DW_pl_reg.md) |
| [CW_pricod](CW_pricod.md) | [DW_pricod](DW_pricod.md) |
| [CW_prienc](CW_prienc.md) | [DW01_prienc](DW01_prienc.md) |
| [CW_prod_sum](CW_prod_sum.md) | [DW02_prod_sum](DW02_prod_sum.md) |
| [CW_prod_sum_pipe](CW_prod_sum_pipe.md) | [DW_prod_sum_pipe](DW_prod_sum_pipe.md) |
| [CW_pulse_sync](CW_pulse_sync.md) | [DW_pulse_sync](DW_pulse_sync.md) |
| [CW_ram_2r_w_a_dff](CW_ram_2r_w_a_dff.md) | [DW_ram_2r_w_a_dff](DW_ram_2r_w_a_dff.md) |
| [CW_ram_2r_w_s_dff](CW_ram_2r_w_s_dff.md) | [DW_ram_2r_w_s_dff](DW_ram_2r_w_s_dff.md) |
| [CW_ram_r_w_a_dff](CW_ram_r_w_a_dff.md) | [DW_ram_r_w_a_dff](DW_ram_r_w_a_dff.md) |
| [CW_ram_r_w_s_dff](CW_ram_r_w_s_dff.md) | [DW_ram_r_w_s_dff](DW_ram_r_w_s_dff.md) |
| [CW_ram_rw_a_dff](CW_ram_rw_a_dff.md) | [DW_ram_rw_a_dff](DW_ram_rw_a_dff.md) |
| [CW_ram_rw_s_dff](CW_ram_rw_s_dff.md) | [DW_ram_rw_s_dff](DW_ram_rw_s_dff.md) |
| [CW_rash](CW_rash.md) | [DW_rash](DW_rash.md) |
| [CW_rbsh](CW_rbsh.md) | [DW_rbsh](DW_rbsh.md) |
| [CW_reset_sync](CW_reset_sync.md) | [DW_reset_sync](DW_reset_sync.md) |
| [CW_satrnd](CW_satrnd.md) | [DW01_satrnd](DW01_satrnd.md) |
| [CW_shad_reg](CW_shad_reg.md) | [DW04_shad_reg](DW04_shad_reg.md) |
| [CW_shifter](CW_shifter.md) | [DW_shifter](DW_shifter.md) |
| [CW_sincos](CW_sincos.md) | [DW_sincos](DW_sincos.md) |
| [CW_sla](CW_sla.md) | [DW_sla](DW_sla.md) |
| [CW_sqrt](CW_sqrt.md) | [DW_sqrt](DW_sqrt.md) |
| [CW_sqrt_pipe](CW_sqrt_pipe.md) | [DW_sqrt_pipe](DW_sqrt_pipe.md) |
| [CW_sqrt_seq](CW_sqrt_seq.md) | [DW_sqrt_seq](DW_sqrt_seq.md) |
| [CW_square](CW_square.md) | [DW_square](DW_square.md) |
| [CW_squarep](CW_squarep.md) | [DW_squarep](DW_squarep.md) |
| [CW_sra](CW_sra.md) | [DW_sra](DW_sra.md) |
| [CW_stack](CW_stack.md) | [DW_stack](DW_stack.md) |
| [CW_stackctl](CW_stackctl.md) | [DW_stackctl](DW_stackctl.md) |
| [CW_sub](CW_sub.md) | [DW01_sub](DW01_sub.md) |
| [CW_sync](CW_sync.md) | [DW_sync](DW_sync.md) |
| [CW_tap](CW_tap.md) | [DW_tap](DW_tap.md) |
| [CW_thermdec](CW_thermdec.md) | [DW_thermdec](DW_thermdec.md) |
| [CW_tree](CW_tree.md) | [DW02_tree](DW02_tree.md) |
| [CW_updn_ctr](CW_updn_ctr.md) | [DW03_updn_ctr](DW03_updn_ctr.md) |
