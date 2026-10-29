// DW_pulseack_sync -- event synchronizer with acknowledge (library-defined
// toggle handshake; see doc/families/mem.md).
//   Event detection on clk_s (pulse_mode): 0 every cycle with event_s = 1,
//     1 a rising edge of event_s, 2 a falling edge, 3 any edge.
//   An event while idle flips the request toggle and sets busy_s; events
//   while busy_s are dropped.
//   Destination: the toggle crosses through DW_sync (f_sync_type); each
//   change seen is one event_d pulse (reg_event 1: from a clk_d flop,
//   0: the edge detector itself). The acknowledge toggle is the synchronized
//   request (ack_delay 0) or its clk_d-registered copy (ack_delay 1); it
//   returns through DW_sync (r_sync_type).
//   Acknowledge seen in clk_s: ack_s pulses (reg_ack 1: from a flop, one
//   cycle later; 0: the edge detector) and busy_s clears.
//   rst_*_n asynchronous, init_*_n synchronous resets. verif_en is ignored.
module DW_pulseack_sync #(parameter reg_event = 1, parameter reg_ack = 1,
                          parameter ack_delay = 0, parameter f_sync_type = 2,
                          parameter r_sync_type = 2, parameter tst_mode = 0,
                          parameter verif_en = 1, parameter pulse_mode = 0) (
  input  clk_s,
  input  rst_s_n,
  input  init_s_n,
  input  event_s,
  input  clk_d,
  input  rst_d_n,
  input  init_d_n,
  input  test,
  output busy_s,
  output ack_s,
  output event_d
);
  // ---- source domain ----
  reg  ev_q, tgl_s, busy, ack_q, ack_p;
  wire ack_t;                                      // returned toggle
  wire hit = (pulse_mode == 0) ? event_s
           : (pulse_mode == 1) ? (event_s & ~ev_q)
           : (pulse_mode == 2) ? (~event_s & ev_q)
           :                     (event_s ^ ev_q);
  wire ack_evt = ack_t ^ ack_q;
  wire go = hit & ~busy;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n) begin
      ev_q <= 1'b0; tgl_s <= 1'b0; busy <= 1'b0; ack_q <= 1'b0; ack_p <= 1'b0;
    end else if (!init_s_n) begin
      ev_q <= 1'b0; tgl_s <= 1'b0; busy <= 1'b0; ack_q <= 1'b0; ack_p <= 1'b0;
    end else begin
      ev_q  <= event_s;
      tgl_s <= tgl_s ^ go;
      busy  <= go | (busy & ~ack_evt);
      ack_q <= ack_t;
      ack_p <= ack_evt;
    end
  assign busy_s = busy;
  assign ack_s  = reg_ack ? ack_p : ack_evt;

  // ---- destination domain ----
  wire tgl_d;
  reg  tgl_q, ev_d_q;
  wire pulse = tgl_d ^ tgl_q;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin tgl_q <= 1'b0;  ev_d_q <= 1'b0;  end
    else if (!init_d_n) begin tgl_q <= 1'b0;  ev_d_q <= 1'b0;  end
    else                begin tgl_q <= tgl_d; ev_d_q <= pulse; end
  assign event_d = reg_event ? ev_d_q : pulse;
  wire ack_d = ack_delay ? tgl_q : tgl_d;

  DW_sync #(.width(1), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_fwd (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(tgl_s),
    .test(test), .data_d(tgl_d));
  DW_sync #(.width(1), .f_sync_type(r_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_rev (
    .clk_d(clk_s), .rst_d_n(rst_s_n), .init_d_n(init_s_n), .data_s(ack_d),
    .test(test), .data_d(ack_t));
endmodule
