// DW_pulse_sync -- event (pulse) synchronizer from clk_s to clk_d.
//   Source: each detected event flips a toggle flop.
//     pulse_mode 0: every clk_s cycle with event_s = 1 is an event
//                1: a rising edge of event_s (sampled on clk_s)
//                2: a falling edge   3: any edge (toggle)
//   The toggle crosses through DW_sync (f_sync_type, tst_mode, test); each
//   change seen in clk_d is one event_d pulse of one clk_d cycle.
//   reg_event 1: event_d comes from a flop (one clk_d cycle later);
//             0: event_d is the edge detector itself.
//   Events closer together than the synchronizer latency can merge (two
//   toggles in one clk_d cycle cancel): the usual pulse-synchronizer rule.
//   rst_s_n / rst_d_n asynchronous, init_s_n / init_d_n synchronous resets of
//   each domain. verif_en is ignored.
module DW_pulse_sync #(parameter reg_event = 1, parameter f_sync_type = 2,
                       parameter tst_mode = 0, parameter verif_en = 1,
                       parameter pulse_mode = 0) (
  input  clk_s,
  input  rst_s_n,
  input  init_s_n,
  input  event_s,
  input  clk_d,
  input  rst_d_n,
  input  init_d_n,
  input  test,
  output event_d
);
  reg  ev_q, tgl_s;
  wire hit = (pulse_mode == 0) ? event_s
           : (pulse_mode == 1) ? (event_s & ~ev_q)
           : (pulse_mode == 2) ? (~event_s & ev_q)
           :                     (event_s ^ ev_q);
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n)       begin ev_q <= 1'b0;    tgl_s <= 1'b0; end
    else if (!init_s_n) begin ev_q <= 1'b0;    tgl_s <= 1'b0; end
    else                begin ev_q <= event_s; tgl_s <= tgl_s ^ hit; end

  wire tgl_d;
  DW_sync #(.width(1), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_sync (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(tgl_s),
    .test(test), .data_d(tgl_d));

  reg  tgl_q, ev_d_q;
  wire pulse = tgl_d ^ tgl_q;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin tgl_q <= 1'b0;  ev_d_q <= 1'b0;  end
    else if (!init_d_n) begin tgl_q <= 1'b0;  ev_d_q <= 1'b0;  end
    else                begin tgl_q <= tgl_d; ev_d_q <= pulse; end
  assign event_d = reg_event ? ev_d_q : pulse;
endmodule
