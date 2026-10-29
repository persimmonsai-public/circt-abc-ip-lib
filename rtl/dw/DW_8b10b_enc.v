// DW_8b10b_enc -- 8b/10b encoder, 1 to 16 bytes per clock (IEEE 802.3
// clause 36 code; see cip_8b10b_enc1.v for the per-byte code).
//   Byte lanes: the most significant byte (data_in[8*bytes-1 -: 8],
//   k_char[bytes-1]) is encoded first, with the current running disparity;
//   each later lane continues from the previous lane's disparity. Lane l's
//   code-group goes to the matching 10-bit field of data_out.
//   Registers (data_out and rd), updated when enabled:
//     rd       = the running disparity the next data will be encoded with
//     data_out = the code-groups of the last data encoded
//   en_mode     0: enable is ignored; 1: registers update only when enable = 1
//   init_rd_n   synchronous, active low (when enabled):
//     init_mode 0: rd = init_rd_val; nothing is encoded that cycle
//     init_mode 1: this cycle's data is encoded starting from init_rd_val
//   rst_mode    0: rst_n asynchronous; 1: synchronous. Reset: rd = 0 (RD-),
//               data_out = 0.
//   op_iso_mode is accepted and ignored.
// Library-defined: all of the above except the code itself (no public
// datasheet). Interface: Synopsys's public DW_8b10b_enc_inst.v / _inst.vhd.
module DW_8b10b_enc #(parameter bytes = 2, parameter k28_5_only = 0,
                      parameter en_mode = 1, parameter init_mode = 1,
                      parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input                  clk,
  input                  rst_n,
  input                  init_rd_n,
  input                  init_rd_val,
  input  [bytes-1:0]     k_char,
  input  [bytes*8-1:0]   data_in,
  output                 rd,
  output [bytes*10-1:0]  data_out,
  input                  enable
);
  reg                 rd_q;
  reg [bytes*10-1:0]  do_q;
  wire [bytes:0]      rdc;
  wire [bytes*10-1:0] enc;
  assign rdc[0] = (!init_rd_n && init_mode != 0) ? init_rd_val : rd_q;
  genvar l;
  generate for (l = 0; l < bytes; l = l + 1) begin : g_lane
    cip_8b10b_enc1 #(.k28_5_only(k28_5_only)) u_enc (
      .rd_in(rdc[l]), .k(k_char[bytes-1-l]), .din(data_in[(bytes-l)*8-1 -: 8]),
      .cg(enc[(bytes-l)*10-1 -: 10]), .rd_out(rdc[l+1]));
  end endgenerate
  wire en       = (en_mode == 0) || enable;
  wire only_rd  = !init_rd_n && init_mode == 0;
  wire rd_d     = only_rd ? init_rd_val : rdc[bytes];
  wire [bytes*10-1:0] do_d = only_rd ? do_q : enc;
  generate if (rst_mode == 0) begin : g_arst
    always @(posedge clk or negedge rst_n)
      if (!rst_n)  begin rd_q <= 1'b0; do_q <= {bytes*10{1'b0}}; end
      else if (en) begin rd_q <= rd_d; do_q <= do_d; end
  end else begin : g_srst
    always @(posedge clk)
      if (!rst_n)  begin rd_q <= 1'b0; do_q <= {bytes*10{1'b0}}; end
      else if (en) begin rd_q <= rd_d; do_q <= do_d; end
  end endgenerate
  assign rd       = rd_q;
  assign data_out = do_q;
endmodule
