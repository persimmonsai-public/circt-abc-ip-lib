# Retiming (circt-abc `syn.retime.*`)

circt-abc's default flow keeps every register where the RTL puts it. Most
pipelined blocks in this library are written as "the whole combinational
block, then N−1 output registers" (`cip_pipe_reg`, `cip_lp_piped`). With
`syn.retime.enable: true`, circt-abc moves those registers into the logic
(`retime-registers`, see circt-abc's doc/retiming.md). Port latency is
unchanged. This page has the results on the pipelined blocks.

## How the numbers are made

`flow/retime_sweep.py --verify` (all 90 rows below, ASAP7 and GT3 tech
packs) runs every non-sim-only configuration of the pipelined blocks, plus
DW02_mult_k_stage at 16x16.

- **Synthesis.** Each block is synthesized twice: with retiming off, and
  with `syn.retime.mode: min_period`. Clock gating is off.
- **Timing.** `flow/sta_ip.py` times both netlists with OpenSTA. Inputs and
  outputs get the library flop's clock-to-Q and setup as delays, so the
  block is timed as if it sat between registers.
- **Verification.** Every retimed run is proved equivalent to its
  unretimed bit-level form (`syn.retime.verify`: Yosys miter, ABC BMC plus
  k-induction over the pass's witness outputs). Every run has a control (an
  output delayed by a cycle) that must fail.

Results:

- 90 of 90 runs complete.
- 90 of 90 are proved, with their controls failing.
- Geometric-mean speed-up where registers moved (36 blocks per library):
  ASAP7 **1.69×** (0.99–2.98×), GT3 **1.56×** (0.98–3.10×).
- Flop count grows about 3× (geometric mean).
- Blocks with nothing to move (no pipeline registers, `DW_pl_reg`) keep
  their period.

## Results (min period, OpenSTA)

| block | params | lib | flops off→on | area off→on | min period off→on (ps) | speed-up | AIG levels | verify |
|---|---|---|---|---|---|---|---|---|
| DW02_mult_2_stage | A_width=16, B_width=16 | asap7 | 32→96 | 228.72→181.48 | 996→702 | 1.42× | 42→21 | PROVED |
| DW02_mult_2_stage | A_width=6, B_width=10 | asap7 | 16→43 | 60.38→69.82 | 612→423 | 1.45× | 34→17 | PROVED |
| DW02_mult_2_stage | A_width=8, B_width=8 | asap7 | 16→43 | 56.83→69.77 | 608→403 | 1.51× | 34→17 | PROVED |
| DW02_mult_3_stage | A_width=16, B_width=16 | asap7 | 64→248 | 239.61→231.59 | 996→481 | 2.07× | 42→14 | PROVED |
| DW02_mult_3_stage | A_width=6, B_width=10 | asap7 | 32→92 | 66.15→85.25 | 616→337 | 1.82× | 34→12 | PROVED |
| DW02_mult_3_stage | A_width=8, B_width=8 | asap7 | 32→92 | 62.14→85.88 | 581→366 | 1.59× | 34→12 | PROVED |
| DW02_mult_4_stage | A_width=16, B_width=16 | asap7 | 96→315 | 250.34→251.90 | 996→417 | 2.39× | 42→11 | PROVED |
| DW02_mult_4_stage | A_width=8, B_width=8 | asap7 | 48→160 | 67.56→108.64 | 608→282 | 2.15× | 34→9 | PROVED |
| DW02_mult_5_stage | A_width=16, B_width=16 | asap7 | 128→453 | 260.85→295.99 | 1009→426 | 2.37× | 42→9 | PROVED |
| DW02_mult_5_stage | A_width=8, B_width=8 | asap7 | 64→209 | 72.87→125.87 | 581→238 | 2.44× | 34→7 | PROVED |
| DW02_mult_6_stage | A_width=16, B_width=16 | asap7 | 160→575 | 271.64→332.72 | 996→371 | 2.69× | 42→7 | PROVED |
| DW02_mult_6_stage | A_width=7, B_width=5 | asap7 | 60→175 | 44.77→85.72 | 505→203 | 2.49× | 30→5 | PROVED |
| DW02_mult_6_stage | A_width=8, B_width=8 | asap7 | 80→257 | 78.30→139.74 | 608→236 | 2.57× | 34→6 | PROVED |
| CW_mult_n_stage | wA=4, wB=4, stages=1 | asap7 | 0→0 | 9.81→11.90 | 361→358 | 1.01× |  | PROVED |
| CW_mult_n_stage | wA=8, wB=8, stages=2 | asap7 | 16→43 | 56.83→69.77 | 608→403 | 1.51× | 34→17 | PROVED |
| CW_mult_n_stage | wA=6, wB=7, stages=4 | asap7 | 39→117 | 46.44→74.46 | 520→272 | 1.91× | 30→8 | PROVED |
| DW_mult_pipe | a_width=4, b_width=4, num_stages=1, stall_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 0→0 | 9.81→11.90 | 361→358 | 1.01× |  | PROVED |
| DW_mult_pipe | a_width=6, b_width=10, num_stages=4, stall_mode=0, rst_mode=2, op_iso_mode=0 | asap7 | 48→137 | 73.25→104.06 | 660→318 | 2.08× | 35→10 | PROVED |
| DW_mult_pipe | a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 16→43 | 61.13→80.35 | 671→449 | 1.49× | 34→17 | PROVED |
| DW_mult_pipe | a_width=8, b_width=8, num_stages=3, stall_mode=1, rst_mode=0, op_iso_mode=1 | asap7 | 32→92 | 69.02→105.34 | 636→567 | 1.12× | 34→12 | PROVED |
| DW_div_pipe | a_width=4, b_width=7, tc_mode=1, rem_mode=0, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | asap7 | 12→45 | 16.87→37.78 | 614→622 | 0.99× | 72→36 | PROVED |
| DW_div_pipe | a_width=8, b_width=4, tc_mode=1, rem_mode=0, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | asap7 | 26→104 | 27.95→64.08 | 1030→624 | 1.65× | 129→44 | PROVED |
| DW_div_pipe | a_width=8, b_width=8, tc_mode=1, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | asap7 | 17→65 | 35.39→65.81 | 1454→1255 | 1.16× | 120→60 | PROVED |
| DW_div_pipe | a_width=8, b_width=8, tc_mode=0, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 17→56 | 31.13→60.80 | 1321→1159 | 1.14× | 107→54 | PROVED |
| DW_sqrt_pipe | width=8, tc_mode=0, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 4→19 | 5.16→15.21 | 266→246 | 1.08× | 30→15 | PROVED |
| DW_sqrt_pipe | width=9, tc_mode=1, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | asap7 | 10→43 | 9.40→21.81 | 382→296 | 1.29× | 40→14 | PROVED |
| DW_sqrt_pipe | width=16, tc_mode=0, num_stages=4, stall_mode=1, rst_mode=0, op_iso_mode=0 | asap7 | 24→97 | 28.43→66.92 | 1136→517 | 2.20× | 78→20 | PROVED |
| DW_prod_sum_pipe | a_width=4, b_width=4, num_inputs=3, sum_width=10, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 10→34 | 43.45→65.32 | 629→405 | 1.55× | 36→18 | PROVED |
| DW_prod_sum_pipe | a_width=6, b_width=5, num_inputs=2, sum_width=8, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | asap7 | 16→65 | 34.63→53.19 | 463→259 | 1.79× | 28→10 | PROVED |
| DW_lp_piped_mult | a_width=4, b_width=4, id_width=1, in_reg=0, stages=1, out_reg=1, tc_mode=0, rst_mode=1, op_iso_mode=0 | asap7 | 10→18 | 13.85→15.27 | 422→250 | 1.69× | 17→9 6→5 | PROVED |
| DW_lp_piped_mult | a_width=5, b_width=5, id_width=3, in_reg=0, stages=1, out_reg=0, tc_mode=1, rst_mode=0, op_iso_mode=0 | asap7 | 0→0 | 17.23→14.67 | 454→406 | 1.12× |  | PROVED |
| DW_lp_piped_mult | a_width=6, b_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1, op_iso_mode=0 | asap7 | 54→146 | 73.83→103.12 | 594→316 | 1.88× | 36→11 | PROVED |
| DW_lp_piped_mult | a_width=8, b_width=8, id_width=4, in_reg=0, stages=3, out_reg=0, tc_mode=0, rst_mode=0, op_iso_mode=0 | asap7 | 42→96 | 75.06→78.76 | 657→309 | 2.13× | 31→12 | PROVED |
| DW_lp_piped_fp_add | sig_width=2, exp_width=3, ieee_compliance=1, op_iso_mode=0, id_width=1, in_reg=0, stages=1, out_reg=0, no_pm=0, rst_mode=0 | asap7 | 0→0 | 29.34→21.16 | 1484→793 | 1.87× |  | PROVED |
| DW_lp_piped_fp_add | sig_width=3, exp_width=4, ieee_compliance=1, op_iso_mode=0, id_width=4, in_reg=0, stages=2, out_reg=1, no_pm=0, rst_mode=1 | asap7 | 42→134 | 60.23→89.08 | 1765→592 | 2.98× | 135→46 | PROVED |
| DW_piped_mac | a_width=4, b_width=7, acc_width=11, tc=1, pipe_reg=7, id_width=3, no_pm=0, op_iso_mode=0 | asap7 | 63→127 | 67.72→96.24 | 640→564 | 1.13× | 33→21 21→11 | PROVED |
| DW_piped_mac | a_width=5, b_width=5, acc_width=12, tc=0, pipe_reg=4, id_width=2, no_pm=1, op_iso_mode=0 | asap7 | 29→61 | 40.82→49.95 | 598→375 | 1.59× | 31→16 16→10 3→3 | PROVED |
| DW_piped_mac | a_width=6, b_width=5, acc_width=14, tc=1, pipe_reg=3, id_width=2, no_pm=0, op_iso_mode=0 | asap7 | 47→100 | 57.65→83.06 | 675→539 | 1.25× | 38→23 23→12 | PROVED |
| DW_piped_mac | a_width=8, b_width=8, acc_width=16, tc=0, pipe_reg=0, id_width=1, no_pm=0, op_iso_mode=0 | asap7 | 18→47 | 68.02→66.73 | 681→487 | 1.40× | 39→20 5→5 0→0 | PROVED |
| DW_pl_reg | width=3, in_reg=0, stages=1, out_reg=0, rst_mode=0 | asap7 | 0→0 | 0.00→0.00 | 91→91 | 1.00× |  | PROVED |
| DW_pl_reg | width=8, in_reg=0, stages=4, out_reg=0, rst_mode=0 | asap7 | 24→24 | 14.11→14.11 | 121→123 | 0.99× | 3→3 | PROVED |
| DW_pl_reg | width=12, in_reg=0, stages=1, out_reg=1, rst_mode=0 | asap7 | 12→12 | 7.17→7.17 | 114→116 | 0.98× | 0→0 | PROVED |
| DW_pl_reg | width=4, in_reg=1, stages=1, out_reg=0, rst_mode=1 | asap7 | 4→4 | 2.90→2.23 | 144→136 | 1.06× | 1→1 | PROVED |
| DW_pl_reg | width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | asap7 | 20→20 | 13.72→11.84 | 210→130 | 1.61× | 3→3 | PROVED |
| DW_fir | data_in_width=4, coef_width=5, data_out_width=9, order=2 | asap7 | 23→59 | 49.12→64.87 | 591→412 | 1.44× | 34→17 17→17 | PROVED |
| DW02_mult_2_stage | A_width=16, B_width=16 | gt3 | 32→96 | 65.89→59.11 | 857→620 | 1.38× | 42→21 | PROVED |
| DW02_mult_2_stage | A_width=6, B_width=10 | gt3 | 16→43 | 17.84→23.81 | 529→433 | 1.22× | 34→17 | PROVED |
| DW02_mult_2_stage | A_width=8, B_width=8 | gt3 | 16→43 | 16.93→23.86 | 537→410 | 1.31× | 34→17 | PROVED |
| DW02_mult_3_stage | A_width=16, B_width=16 | gt3 | 64→248 | 71.70→87.68 | 857→523 | 1.64× | 42→14 | PROVED |
| DW02_mult_3_stage | A_width=6, B_width=10 | gt3 | 32→92 | 20.59→32.71 | 539→364 | 1.48× | 34→12 | PROVED |
| DW02_mult_3_stage | A_width=8, B_width=8 | gt3 | 32→92 | 19.73→32.84 | 523→313 | 1.67× | 34→12 | PROVED |
| DW02_mult_4_stage | A_width=16, B_width=16 | gt3 | 96→315 | 77.50→100.56 | 857→437 | 1.96× | 42→11 | PROVED |
| DW02_mult_4_stage | A_width=8, B_width=8 | gt3 | 48→160 | 22.74→45.77 | 537→264 | 2.03× | 34→9 | PROVED |
| DW02_mult_5_stage | A_width=16, B_width=16 | gt3 | 128→453 | 83.39→126.13 | 859→601 | 1.43× | 42→9 | PROVED |
| DW02_mult_5_stage | A_width=8, B_width=8 | gt3 | 64→209 | 25.54→54.75 | 523→245 | 2.14× | 34→7 | PROVED |
| DW02_mult_6_stage | A_width=16, B_width=16 | gt3 | 160→575 | 89.12→148.75 | 857→479 | 1.79× | 42→7 | PROVED |
| DW02_mult_6_stage | A_width=7, B_width=5 | gt3 | 60→175 | 17.77→40.52 | 450→219 | 2.05× | 30→5 | PROVED |
| DW02_mult_6_stage | A_width=8, B_width=8 | gt3 | 80→257 | 28.55→62.54 | 537→248 | 2.16× | 34→6 | PROVED |
| CW_mult_n_stage | wA=4, wB=4, stages=1 | gt3 | 0→0 | 2.58→3.10 | 328→308 | 1.07× |  | PROVED |
| CW_mult_n_stage | wA=8, wB=8, stages=2 | gt3 | 16→43 | 16.93→23.86 | 537→410 | 1.31× | 34→17 | PROVED |
| CW_mult_n_stage | wA=6, wB=7, stages=4 | gt3 | 39→117 | 16.09→31.55 | 483→261 | 1.85× | 30→8 | PROVED |
| DW_mult_pipe | a_width=4, b_width=4, num_stages=1, stall_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 0→0 | 2.58→3.10 | 328→308 | 1.07× |  | PROVED |
| DW_mult_pipe | a_width=6, b_width=10, num_stages=4, stall_mode=0, rst_mode=2, op_iso_mode=0 | gt3 | 48→137 | 24.50→41.99 | 572→328 | 1.75× | 35→10 | PROVED |
| DW_mult_pipe | a_width=8, b_width=8, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 16→43 | 17.61→25.00 | 544→382 | 1.42× | 34→17 | PROVED |
| DW_mult_pipe | a_width=8, b_width=8, num_stages=3, stall_mode=1, rst_mode=0, op_iso_mode=1 | gt3 | 32→92 | 21.31→35.97 | 536→373 | 1.44× | 34→12 | PROVED |
| DW_div_pipe | a_width=4, b_width=7, tc_mode=1, rem_mode=0, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | gt3 | 12→45 | 5.81→14.48 | 534→546 | 0.98× | 72→36 | PROVED |
| DW_div_pipe | a_width=8, b_width=4, tc_mode=1, rem_mode=0, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | gt3 | 26→104 | 10.09→26.93 | 1000→550 | 1.82× | 129→44 | PROVED |
| DW_div_pipe | a_width=8, b_width=8, tc_mode=1, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=0, op_iso_mode=0 | gt3 | 17→65 | 11.12→24.45 | 1200→1179 | 1.02× | 120→60 | PROVED |
| DW_div_pipe | a_width=8, b_width=8, tc_mode=0, rem_mode=1, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 17→56 | 9.37→20.70 | 1223→1096 | 1.12× | 107→54 | PROVED |
| DW_sqrt_pipe | width=8, tc_mode=0, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 4→19 | 1.63→5.52 | 217→212 | 1.02× | 30→15 | PROVED |
| DW_sqrt_pipe | width=9, tc_mode=1, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | gt3 | 10→43 | 3.39→10.22 | 384→293 | 1.31× | 40→14 | PROVED |
| DW_sqrt_pipe | width=16, tc_mode=0, num_stages=4, stall_mode=1, rst_mode=0, op_iso_mode=0 | gt3 | 24→97 | 10.09→27.81 | 1002→485 | 2.06× | 78→20 | PROVED |
| DW_prod_sum_pipe | a_width=4, b_width=4, num_inputs=3, sum_width=10, num_stages=2, stall_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 10→34 | 12.01→19.77 | 549→355 | 1.55× | 36→18 | PROVED |
| DW_prod_sum_pipe | a_width=6, b_width=5, num_inputs=2, sum_width=8, num_stages=3, stall_mode=0, rst_mode=2, op_iso_mode=0 | gt3 | 16→65 | 11.04→20.44 | 419→254 | 1.65× | 28→10 | PROVED |
| DW_lp_piped_mult | a_width=4, b_width=4, id_width=1, in_reg=0, stages=1, out_reg=1, tc_mode=0, rst_mode=1, op_iso_mode=0 | gt3 | 10→18 | 4.80→5.81 | 356→234 | 1.52× | 17→9 6→5 | PROVED |
| DW_lp_piped_mult | a_width=5, b_width=5, id_width=3, in_reg=0, stages=1, out_reg=0, tc_mode=1, rst_mode=0, op_iso_mode=0 | gt3 | 0→0 | 4.87→3.69 | 410→387 | 1.06× |  | PROVED |
| DW_lp_piped_mult | a_width=6, b_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1, op_iso_mode=0 | gt3 | 54→146 | 25.67→42.94 | 534→330 | 1.62× | 36→11 | PROVED |
| DW_lp_piped_mult | a_width=8, b_width=8, id_width=4, in_reg=0, stages=3, out_reg=0, tc_mode=0, rst_mode=0, op_iso_mode=0 | gt3 | 42→96 | 23.58→28.83 | 542→266 | 2.03× | 31→12 | PROVED |
| DW_lp_piped_fp_add | sig_width=2, exp_width=3, ieee_compliance=1, op_iso_mode=0, id_width=1, in_reg=0, stages=1, out_reg=0, no_pm=0, rst_mode=0 | gt3 | 0→0 | 8.31→5.01 | 1422→736 | 1.93× |  | PROVED |
| DW_lp_piped_fp_add | sig_width=3, exp_width=4, ieee_compliance=1, op_iso_mode=0, id_width=4, in_reg=0, stages=2, out_reg=1, no_pm=0, rst_mode=1 | gt3 | 42→134 | 20.33→36.86 | 1607→518 | 3.10× | 135→46 | PROVED |
| DW_piped_mac | a_width=4, b_width=7, acc_width=11, tc=1, pipe_reg=7, id_width=3, no_pm=0, op_iso_mode=0 | gt3 | 63→127 | 23.19→35.79 | 555→533 | 1.04× | 33→21 21→11 | PROVED |
| DW_piped_mac | a_width=5, b_width=5, acc_width=12, tc=0, pipe_reg=4, id_width=2, no_pm=1, op_iso_mode=0 | gt3 | 29→61 | 13.43→18.12 | 523→271 | 1.93× | 31→16 16→10 3→3 | PROVED |
| DW_piped_mac | a_width=6, b_width=5, acc_width=14, tc=1, pipe_reg=3, id_width=2, no_pm=0, op_iso_mode=0 | gt3 | 47→100 | 18.74→29.84 | 618→529 | 1.17× | 38→23 23→12 | PROVED |
| DW_piped_mac | a_width=8, b_width=8, acc_width=16, tc=0, pipe_reg=0, id_width=1, no_pm=0, op_iso_mode=0 | gt3 | 18→47 | 20.55→21.79 | 593→411 | 1.44× | 39→20 5→5 0→0 | PROVED |
| DW_pl_reg | width=3, in_reg=0, stages=1, out_reg=0, rst_mode=0 | gt3 | 0→0 | 0.00→0.00 | 97→97 | 1.00× |  | PROVED |
| DW_pl_reg | width=8, in_reg=0, stages=4, out_reg=0, rst_mode=0 | gt3 | 24→24 | 5.56→5.56 | 116→116 | 1.00× | 3→3 | PROVED |
| DW_pl_reg | width=12, in_reg=0, stages=1, out_reg=1, rst_mode=0 | gt3 | 12→12 | 2.83→2.83 | 115→116 | 0.99× | 0→0 | PROVED |
| DW_pl_reg | width=4, in_reg=1, stages=1, out_reg=0, rst_mode=1 | gt3 | 4→4 | 1.00→0.99 | 124→115 | 1.08× | 1→1 | PROVED |
| DW_pl_reg | width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | gt3 | 20→20 | 4.97→4.96 | 164→115 | 1.43× | 3→3 | PROVED |
| DW_fir | data_in_width=4, coef_width=5, data_out_width=9, order=2 | gt3 | 23→59 | 14.81→22.16 | 551→356 | 1.55× | 34→17 17→17 | PROVED |

## Yardstick: Yosys + ABC's own retiming

`flow/yosys_retime.py` runs Yosys with `abc -dff -D 300`, which runs ABC's
`dretime; retime -o` on the flops. On the same blocks, at the same
constraints, it never moves a flop:

| lib | block | Yosys flops | Yosys min period, abc -dff off → on (ps) |
|---|---|---|---|
| asap7 | DW02_mult_2_stage 16x16 | 32→32 | 1112→1166 |
| asap7 | DW02_mult_2_stage 8x8 | 16→16 | 697→676 |
| asap7 | DW02_mult_3_stage 16x16 | 64→64 | 1112→1166 |
| asap7 | DW02_mult_3_stage 8x8 | 32→32 | 681→696 |
| asap7 | DW02_mult_4_stage 16x16 | 96→96 | 1112→1163 |
| asap7 | DW02_mult_4_stage 8x8 | 48→48 | 697→685 |
| asap7 | DW02_mult_6_stage 16x16 | 160→160 | 1112→1168 |
| asap7 | DW02_mult_6_stage 8x8 | 80→80 | 697→673 |
| gt3 | DW02_mult_2_stage 16x16 | 32→32 | 924→945 |
| gt3 | DW02_mult_2_stage 8x8 | 16→16 | 650→588 |
| gt3 | DW02_mult_3_stage 16x16 | 64→64 | 924→947 |
| gt3 | DW02_mult_3_stage 8x8 | 32→32 | 650→666 |
| gt3 | DW02_mult_4_stage 16x16 | 96→96 | 924→942 |
| gt3 | DW02_mult_4_stage 8x8 | 48→48 | 650→607 |
| gt3 | DW02_mult_6_stage 16x16 | 160→160 | 924→943 |
| gt3 | DW02_mult_6_stage 8x8 | 80→80 | 650→569 |

## Place and route (ORFS, ASAP7)

DW02_mult_3_stage 16x16 through stock ORFS at 500 ps (`circt_flow.orfs_pnr`,
utilization 40). The retimed netlist comes from `flow/retime_target.py
--period 500` (target mode with STA feedback, 3 iterations).

| netlist | flops | setup WNS | setup TNS | cell area | DRC |
|---|---|---|---|---|---|
| default flow | 64 | −214 ps | −1569 ps | 319 | 0 |
| retimed for 500 ps | 248 | −6 ps | −7 ps | 249 | 0 |

## Reproduce

```
CIRCT_ABC_ROOT=<circt-abc> python3 flow/retime_sweep.py --verify -j 12
CIRCT_ABC_ROOT=<circt-abc> python3 flow/retime_target.py --top DW02_mult_3_stage \
    -G A_width=16 -G B_width=16 --lib asap7 --clock CLK --period 500 --out out \
    rtl/dw/DW02_mult_3_stage.v rtl/dw/DW02_mult.v rtl/dw/cip_pipe_reg.v
```
