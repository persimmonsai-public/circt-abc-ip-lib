// DW_data_sync -- data bus synchronizer with acknowledge (library-defined
// toggle handshake; see doc/families/mem.md).
//   Send detection on clk_s (send_mode): 0 every cycle with send_s = 1,
//     1 a rising edge of send_s, 2 a falling edge, 3 any edge.
//   Idle source (or busy, with the acknowledge arriving in this cycle and
//     nothing pending): a send captures data_s into the holding register,
//     flips the request toggle and makes (keeps) the source busy.
//   Busy source: pend_mode 1 keeps one further send (with its data) pending;
//     pend_mode 0, or a pending word already held, drops the send.
//   Destination: the request toggle crosses through DW_sync (f_sync_type);
//     each change seen loads the holding register into data_d and pulses
//     data_avail_d (both from clk_d flops). The acknowledge toggle is the
//     synchronized request itself (ack_delay 0) or its clk_d-registered copy,
//     i.e. after data_d is loaded (ack_delay 1); it returns through DW_sync
//     (r_sync_type).
//   Acknowledge seen in clk_s: done_s pulses for one cycle; a pending word is
//     launched at once, otherwise the source becomes idle.
//   empty_s = !busy; full_s = busy and no further send can be kept
//   (pend_mode 0, or a word already pending).
//   rst_*_n asynchronous, init_*_n synchronous resets. verif_en is ignored.
module DW_data_sync #(parameter width = 8, parameter pend_mode = 0,
                      parameter ack_delay = 1, parameter f_sync_type = 2,
                      parameter r_sync_type = 2, parameter tst_mode = 0,
                      parameter verif_en = 1, parameter send_mode = 0) (
  input              clk_s,
  input              rst_s_n,
  input              init_s_n,
  input              send_s,
  input  [width-1:0] data_s,
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  input              test,
  output             empty_s,
  output             full_s,
  output             done_s,
  output             data_avail_d,
  output [width-1:0] data_d
);
  // ---- source domain ----
  reg  [width-1:0] hold, pend;
  reg              snd_q, tgl_s, busy, pend_v, ack_q, done_q;
  wire             ack_s;
  wire send = (send_mode == 0) ? send_s
            : (send_mode == 1) ? (send_s & ~snd_q)
            : (send_mode == 2) ? (~send_s & snd_q)
            :                    (send_s ^ snd_q);
  wire ack_evt = ack_s ^ ack_q;
  wire free        = ~busy | (ack_evt & ~pend_v);   // nothing (left) in flight
  wire launch_new  = send & free;
  wire launch_pend = ack_evt & pend_v;
  wire keep        = (pend_mode == 1) & send & ~free & (~pend_v | launch_pend);
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n) begin
      hold <= {width{1'b0}}; pend <= {width{1'b0}};
      snd_q <= 1'b0; tgl_s <= 1'b0; busy <= 1'b0; pend_v <= 1'b0; ack_q <= 1'b0; done_q <= 1'b0;
    end else if (!init_s_n) begin
      hold <= {width{1'b0}}; pend <= {width{1'b0}};
      snd_q <= 1'b0; tgl_s <= 1'b0; busy <= 1'b0; pend_v <= 1'b0; ack_q <= 1'b0; done_q <= 1'b0;
    end else begin
      snd_q  <= send_s;
      ack_q  <= ack_s;
      done_q <= ack_evt & busy;
      if (launch_new)       hold <= data_s;
      else if (launch_pend) hold <= pend;
      if (keep)             pend <= data_s;
      tgl_s  <= tgl_s ^ (launch_new | launch_pend);
      busy   <= launch_new | launch_pend | (busy & ~ack_evt);
      pend_v <= keep | (pend_v & ~launch_pend);
    end
  assign empty_s = ~busy;
  assign full_s  = busy & ((pend_mode == 0) | pend_v);
  assign done_s  = done_q;

  // ---- destination domain ----
  wire             tgl_d;
  reg              tgl_q, avail_q;
  reg  [width-1:0] data_q;
  wire             evt = tgl_d ^ tgl_q;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin tgl_q <= 1'b0; avail_q <= 1'b0; data_q <= {width{1'b0}}; end
    else if (!init_d_n) begin tgl_q <= 1'b0; avail_q <= 1'b0; data_q <= {width{1'b0}}; end
    else begin
      tgl_q <= tgl_d; avail_q <= evt;
      if (evt) data_q <= hold;
    end
  assign data_avail_d = avail_q;
  assign data_d       = data_q;
  wire ack_d = ack_delay ? tgl_q : tgl_d;

  DW_sync #(.width(1), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_fwd (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(tgl_s),
    .test(test), .data_d(tgl_d));
  DW_sync #(.width(1), .f_sync_type(r_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_rev (
    .clk_d(clk_s), .rst_d_n(rst_s_n), .init_d_n(init_s_n), .data_s(ack_d),
    .test(test), .data_d(ack_s));
endmodule
