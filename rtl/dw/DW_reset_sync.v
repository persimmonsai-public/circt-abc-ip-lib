// DW_reset_sync -- coordinated clear of two clock domains (library-defined
// four-phase handshake; see doc/families/mem.md).
//   A clear sequence starts in clk_s when the source is idle and clr_s = 1,
//   or when a request from clr_d (below) arrives. Then:
//     source: clr_sync_s pulses for one clk_s cycle and the request level
//             req goes high (clr_in_prog_s high from here on);
//     dest:   req, synchronized (f_sync_type), rises -> clr_sync_d pulses for
//             one clk_d cycle, ack goes high and is synchronized back
//             (r_sync_type);
//     source: ack seen -> req low;  dest: req low seen -> clr_cmplt_d pulse,
//             ack low;  source: ack low seen -> clr_cmplt_s pulse, idle.
//   clr_d = 1 while the destination is idle and has no request pending sets
//   a request flag; it is carried to clk_s (r_sync_type) and cleared when the
//   sequence it started reaches clk_d.  clr_s / clr_d at other times are
//   ignored.
//   clr_in_prog_s / clr_in_prog_d: reg_in_prog 1 = straight from state flops;
//   0 = also high in the cycle that starts the phase (combinational).
//   clk_d_faster and verif_en are accepted and ignored; tst_mode / test go to
//   the DW_sync instances. rst_*_n asynchronous, init_*_n synchronous.
module DW_reset_sync #(parameter f_sync_type = 2, parameter r_sync_type = 2,
                       parameter clk_d_faster = 1, parameter reg_in_prog = 1,
                       parameter tst_mode = 0, parameter verif_en = 1) (
  input  clk_s,
  input  rst_s_n,
  input  init_s_n,
  input  clr_s,
  output clr_sync_s,
  output clr_in_prog_s,
  output clr_cmplt_s,
  input  clk_d,
  input  rst_d_n,
  input  init_d_n,
  input  clr_d,
  output clr_in_prog_d,
  output clr_sync_d,
  output clr_cmplt_d,
  input  test
);
  // ---- source domain ----
  reg  busy, req, sync_s_q, cmplt_s_q;
  wire ack_s, dreq_s;
  wire start = ~busy & (clr_s | dreq_s);
  wire fin   = busy & ~req & ~ack_s;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n) begin
      busy <= 1'b0; req <= 1'b0; sync_s_q <= 1'b0; cmplt_s_q <= 1'b0;
    end else if (!init_s_n) begin
      busy <= 1'b0; req <= 1'b0; sync_s_q <= 1'b0; cmplt_s_q <= 1'b0;
    end else begin
      busy      <= start | (busy & ~fin);
      req       <= start | (req & ~ack_s);
      sync_s_q  <= start;
      cmplt_s_q <= fin;
    end
  assign clr_sync_s    = sync_s_q;
  assign clr_cmplt_s   = cmplt_s_q;
  assign clr_in_prog_s = reg_in_prog ? busy : (busy | start);

  // ---- destination domain ----
  wire req_d;
  reg  ack, dreq;
  wire rise = req_d & ~ack, fall = ~req_d & ack;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin ack <= 1'b0;  dreq <= 1'b0; end
    else if (!init_d_n) begin ack <= 1'b0;  dreq <= 1'b0; end
    else begin
      ack  <= req_d;
      dreq <= ~rise & (dreq | (clr_d & ~ack & ~req_d));
    end
  assign clr_sync_d    = rise;
  assign clr_cmplt_d   = fall;
  assign clr_in_prog_d = reg_in_prog ? ack : (ack | req_d);

  DW_sync #(.width(1), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_fwd (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(req),
    .test(test), .data_d(req_d));
  DW_sync #(.width(2), .f_sync_type(r_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_rev (
    .clk_d(clk_s), .rst_d_n(rst_s_n), .init_d_n(init_s_n), .data_s({dreq, ack}),
    .test(test), .data_d({dreq_s, ack_s}));
endmodule
