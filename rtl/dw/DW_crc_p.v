// DW_crc_p -- universal parallel (combinational) CRC generator/checker.
//   Polynomial: x^poly_size + sum of c_i x^i, with c = {poly_coef3,
//     poly_coef2, poly_coef1, poly_coef0}[poly_size-1:0] (coefficient 0 in
//     bit 0 of poly_coef0; 4129 = 16'h1021 is CRC-16-CCITT).
//   crc_out = the CRC of data_in alone (a fresh computation every time):
//     register R starts at INIT, data bits are shifted in one at a time in
//     the stream order below (fb = R[msb] ^ bit; R = (R << 1) ^ (fb ? poly : 0)),
//     then C = R ^ XOROUT, presented natural (crc_out[i] = coefficient i)
//     or reflected (crc_out[i] = coefficient poly_size-1-i).
//   crc_ok = (crc_in == crc_out): data_in plus crc_in form a valid record.
// Library-defined (doc/families/code.md), all pinned by the spec check:
//   crc_cfg[0]   : INIT, 0 = all zeros, 1 = all ones
//   crc_cfg[2:1] : XOROUT, 0 = none, 1 = all ones, 2 = ...0101, 3 = ...1010
//   bit_order    : stream order of data_in, and crc_out orientation
//     0  data_in[msb] first ... data_in[0] last;           natural
//     1  data_in[0] first ... data_in[msb] last;           reflected
//     2  bytes from the most significant, each LSB first;  reflected
//     3  bytes from the least significant, each MSB first; natural
//     ("byte" = 8 bits when data_width is a multiple of 8, else the whole
//     word, so 2 acts as 1 and 3 as 0)
// Interface: Synopsys's public DW_crc_p_inst.v / _inst.vhd templates.
module DW_crc_p #(parameter data_width = 16, parameter poly_size = 16,
                  parameter crc_cfg = 7, parameter bit_order = 3,
                  parameter poly_coef0 = 4129, parameter poly_coef1 = 0,
                  parameter poly_coef2 = 0, parameter poly_coef3 = 0) (
  input  [data_width-1:0] data_in,
  input  [poly_size-1:0]  crc_in,
  output                  crc_ok,
  output [poly_size-1:0]  crc_out
);
  localparam integer W = data_width;
  localparam integer N = poly_size;
  localparam integer G = (W % 8 == 0) ? 8 : W;
  localparam [15:0] C0 = poly_coef0, C1 = poly_coef1, C2 = poly_coef2, C3 = poly_coef3;
  localparam [63:0] PC = {C3, C2, C1, C0};
  localparam [N-1:0] P = PC[N-1:0];
  localparam [N-1:0] INIT = (crc_cfg % 2) ? {N{1'b1}} : {N{1'b0}};
  localparam integer XS = (crc_cfg / 2) % 4;
  localparam [63:0] XP64 = (XS == 1) ? {64{1'b1}} : (XS == 2) ? {32{2'b01}}
                         : (XS == 3) ? {32{2'b10}} : 64'd0;
  localparam [N-1:0] XP = XP64[N-1:0];
  localparam [0:0] REFL = (bit_order == 1) || (bit_order == 2);

  wire [N*(W+1)-1:0] r;
  assign r[N-1:0] = INIT;
  genvar j, i;
  generate for (j = 0; j < W; j = j + 1) begin : g_bit
    // data_in bit taken at stream position j
    localparam integer B = (bit_order == 0) ? (W - 1 - j)
                         : (bit_order == 1) ? j
                         : (bit_order == 2) ? (W - (j / G + 1) * G + (j % G))
                         :                    ((j / G) * G + G - 1 - (j % G));
    wire [N-1:0] cur = r[j*N +: N];
    wire         fb  = cur[N-1] ^ data_in[B];
    assign r[(j+1)*N +: N] = {cur[N-2:0], 1'b0} ^ (P & {N{fb}});
  end endgenerate
  wire [N-1:0] c = r[W*N +: N] ^ XP;
  generate for (i = 0; i < N; i = i + 1) begin : g_out
    assign crc_out[i] = REFL ? c[N-1-i] : c[i];
  end endgenerate
  assign crc_ok = (crc_out == crc_in);
endmodule
