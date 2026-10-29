// DW_data_sync_na -- data bus synchronizer without acknowledge.
//   Source (clk_s): send_s = 1 captures data_s into a holding register and
//     flips a request toggle.
//   Destination (clk_d): the toggle crosses through DW_sync (f_sync_type,
//     tst_mode, test); each change seen loads the holding register into
//     data_d and pulses data_avail_d for one clk_d cycle (both from flops,
//     so they change together).
//   There is no handshake: the sender must leave at least the synchronizer
//   latency (plus a clk_d cycle) between sends; sends closer together can be
//   lost or delivered with the newer data.
//   rst_*_n asynchronous, init_*_n synchronous resets. verif_en is ignored.
module DW_data_sync_na #(parameter width = 8, parameter f_sync_type = 2,
                         parameter tst_mode = 0, parameter verif_en = 2) (
  input              clk_s,
  input              rst_s_n,
  input              init_s_n,
  input              send_s,
  input  [width-1:0] data_s,
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  input              test,
  output             data_avail_d,
  output [width-1:0] data_d
);
  reg [width-1:0] hold;
  reg             tgl_s;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n)       begin hold <= {width{1'b0}}; tgl_s <= 1'b0; end
    else if (!init_s_n) begin hold <= {width{1'b0}}; tgl_s <= 1'b0; end
    else if (send_s)    begin hold <= data_s;        tgl_s <= ~tgl_s; end

  wire tgl_d;
  DW_sync #(.width(1), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_sync (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(tgl_s),
    .test(test), .data_d(tgl_d));

  reg             tgl_q, avail_q;
  reg [width-1:0] data_q;
  wire            evt = tgl_d ^ tgl_q;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin tgl_q <= 1'b0; avail_q <= 1'b0; data_q <= {width{1'b0}}; end
    else if (!init_d_n) begin tgl_q <= 1'b0; avail_q <= 1'b0; data_q <= {width{1'b0}}; end
    else begin
      tgl_q <= tgl_d; avail_q <= evt;
      if (evt) data_q <= hold;
    end
  assign data_avail_d = avail_q;
  assign data_d       = data_q;
endmodule
