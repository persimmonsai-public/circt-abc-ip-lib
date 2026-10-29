// DW_8b10b_dec -- 8b/10b decoder, 1 to 16 bytes per clock (IEEE 802.3
// clause 36 code; see cip_8b10b_dec1.v for the per-code-group decode and
// error classification).
//   Lanes: the most significant 10-bit field of data_in is decoded first
//   with the current running disparity; each later lane continues from the
//   previous lane's disparity. Lane l's byte goes to the matching byte of
//   data_out, its flags to k_char / rd_err_bus / code_err_bus bit l
//   (bit bytes-1 = the first lane).
//   All outputs are registered, updated when enabled:
//     rd       = running disparity after the last decoded code-groups
//     data_out, k_char, rd_err_bus, code_err_bus = for those code-groups
//     rd_err = |rd_err_bus, code_err = |code_err_bus, error = rd_err | code_err
//   A code error's byte decodes as 8'h00 with k_char = 0.
//   en_mode, init_rd_n/init_mode, rst_mode as for DW_8b10b_enc
//   (init_mode 0: rd = init_rd_val and the other registers hold). Reset
//   clears every register (rd = RD-). op_iso_mode is accepted and ignored.
// Library-defined: all of the above except the code (no public datasheet).
// Interface: Synopsys's public DW_8b10b_dec_inst.v / _inst.vhd.
module DW_8b10b_dec #(parameter bytes = 2, parameter k28_5_only = 0,
                      parameter en_mode = 0, parameter init_mode = 1,
                      parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input                  clk,
  input                  rst_n,
  input                  init_rd_n,
  input                  init_rd_val,
  input  [bytes*10-1:0]  data_in,
  output                 error,
  output                 rd,
  output [bytes-1:0]     k_char,
  output [bytes*8-1:0]   data_out,
  output                 rd_err,
  output                 code_err,
  input                  enable,
  output [bytes-1:0]     rd_err_bus,
  output [bytes-1:0]     code_err_bus
);
  reg                rd_q;
  reg [bytes*8-1:0]  do_q;
  reg [bytes-1:0]    k_q, re_q, ce_q;
  wire [bytes:0]     rdc;
  wire [bytes*8-1:0] dec;
  wire [bytes-1:0]   kd, red, ced;
  assign rdc[0] = (!init_rd_n && init_mode != 0) ? init_rd_val : rd_q;
  genvar l;
  generate for (l = 0; l < bytes; l = l + 1) begin : g_lane
    cip_8b10b_dec1 #(.k28_5_only(k28_5_only)) u_dec (
      .rd_in(rdc[l]), .cg(data_in[(bytes-l)*10-1 -: 10]),
      .dout(dec[(bytes-l)*8-1 -: 8]), .kout(kd[bytes-1-l]),
      .cerr(ced[bytes-1-l]), .rerr(red[bytes-1-l]), .rd_out(rdc[l+1]));
  end endgenerate
  wire en      = (en_mode == 0) || enable;
  wire only_rd = !init_rd_n && init_mode == 0;
  generate if (rst_mode == 0) begin : g_arst
    always @(posedge clk or negedge rst_n)
      if (!rst_n) begin
        rd_q <= 1'b0; do_q <= {bytes*8{1'b0}};
        k_q <= {bytes{1'b0}}; re_q <= {bytes{1'b0}}; ce_q <= {bytes{1'b0}};
      end else if (en) begin
        if (only_rd) rd_q <= init_rd_val;
        else begin
          rd_q <= rdc[bytes]; do_q <= dec; k_q <= kd; re_q <= red; ce_q <= ced;
        end
      end
  end else begin : g_srst
    always @(posedge clk)
      if (!rst_n) begin
        rd_q <= 1'b0; do_q <= {bytes*8{1'b0}};
        k_q <= {bytes{1'b0}}; re_q <= {bytes{1'b0}}; ce_q <= {bytes{1'b0}};
      end else if (en) begin
        if (only_rd) rd_q <= init_rd_val;
        else begin
          rd_q <= rdc[bytes]; do_q <= dec; k_q <= kd; re_q <= red; ce_q <= ced;
        end
      end
  end endgenerate
  assign rd           = rd_q;
  assign data_out     = do_q;
  assign k_char       = k_q;
  assign rd_err_bus   = re_q;
  assign code_err_bus = ce_q;
  assign rd_err       = |re_q;
  assign code_err     = |ce_q;
  assign error        = (|re_q) | (|ce_q);
endmodule
