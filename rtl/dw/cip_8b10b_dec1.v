// cip_8b10b_dec1 -- one code-group of 8b/10b decoding (internal helper of
// DW_8b10b_dec; no vendor name).
//   cg = abcdei fghj, a = cg[9]; rd_in/rd_out 0 = RD-, 1 = RD+.
//   The code-group is decoded by sub-blocks to a candidate (byte, k), which
//   is re-encoded (cip_8b10b_enc1) in both running disparities:
//     valid in the current RD    -> no error
//     valid only in the other RD -> rerr (running disparity error)
//     valid in neither           -> cerr (code error); dout = 0, kout = 0
//   rd_out follows the IEEE 802.3 36.2.4.4 sub-block rules on the received
//   bits whether or not the code-group is valid.
//   k28_5_only = 1: K28.5 is the only special code-group; the others are
//   code errors (library-defined).
module cip_8b10b_dec1 #(parameter k28_5_only = 0) (
  input        rd_in,
  input  [9:0] cg,
  output [7:0] dout,
  output       kout,
  output       cerr,
  output       rerr,
  output       rd_out
);
  wire [5:0] g6 = cg[9:4];
  wire [3:0] g4 = cg[3:0];
  reg v6, k28; reg [4:0] x;
  always @* begin
    v6 = 1'b0; x = 5'd0; k28 = 1'b0;
    case (g6)
      6'b000101: begin v6 = 1'b1; x = 5'd23; k28 = 1'b0; end
      6'b000110: begin v6 = 1'b1; x = 5'd8; k28 = 1'b0; end
      6'b000111: begin v6 = 1'b1; x = 5'd7; k28 = 1'b0; end
      6'b001001: begin v6 = 1'b1; x = 5'd27; k28 = 1'b0; end
      6'b001010: begin v6 = 1'b1; x = 5'd4; k28 = 1'b0; end
      6'b001011: begin v6 = 1'b1; x = 5'd20; k28 = 1'b0; end
      6'b001100: begin v6 = 1'b1; x = 5'd24; k28 = 1'b0; end
      6'b001101: begin v6 = 1'b1; x = 5'd12; k28 = 1'b0; end
      6'b001110: begin v6 = 1'b1; x = 5'd28; k28 = 1'b0; end
      6'b001111: begin v6 = 1'b1; x = 5'd28; k28 = 1'b1; end
      6'b010001: begin v6 = 1'b1; x = 5'd29; k28 = 1'b0; end
      6'b010010: begin v6 = 1'b1; x = 5'd2; k28 = 1'b0; end
      6'b010011: begin v6 = 1'b1; x = 5'd18; k28 = 1'b0; end
      6'b010100: begin v6 = 1'b1; x = 5'd31; k28 = 1'b0; end
      6'b010101: begin v6 = 1'b1; x = 5'd10; k28 = 1'b0; end
      6'b010110: begin v6 = 1'b1; x = 5'd26; k28 = 1'b0; end
      6'b010111: begin v6 = 1'b1; x = 5'd15; k28 = 1'b0; end
      6'b011000: begin v6 = 1'b1; x = 5'd0; k28 = 1'b0; end
      6'b011001: begin v6 = 1'b1; x = 5'd6; k28 = 1'b0; end
      6'b011010: begin v6 = 1'b1; x = 5'd22; k28 = 1'b0; end
      6'b011011: begin v6 = 1'b1; x = 5'd16; k28 = 1'b0; end
      6'b011100: begin v6 = 1'b1; x = 5'd14; k28 = 1'b0; end
      6'b011101: begin v6 = 1'b1; x = 5'd1; k28 = 1'b0; end
      6'b011110: begin v6 = 1'b1; x = 5'd30; k28 = 1'b0; end
      6'b100001: begin v6 = 1'b1; x = 5'd30; k28 = 1'b0; end
      6'b100010: begin v6 = 1'b1; x = 5'd1; k28 = 1'b0; end
      6'b100011: begin v6 = 1'b1; x = 5'd17; k28 = 1'b0; end
      6'b100100: begin v6 = 1'b1; x = 5'd16; k28 = 1'b0; end
      6'b100101: begin v6 = 1'b1; x = 5'd9; k28 = 1'b0; end
      6'b100110: begin v6 = 1'b1; x = 5'd25; k28 = 1'b0; end
      6'b100111: begin v6 = 1'b1; x = 5'd0; k28 = 1'b0; end
      6'b101000: begin v6 = 1'b1; x = 5'd15; k28 = 1'b0; end
      6'b101001: begin v6 = 1'b1; x = 5'd5; k28 = 1'b0; end
      6'b101010: begin v6 = 1'b1; x = 5'd21; k28 = 1'b0; end
      6'b101011: begin v6 = 1'b1; x = 5'd31; k28 = 1'b0; end
      6'b101100: begin v6 = 1'b1; x = 5'd13; k28 = 1'b0; end
      6'b101101: begin v6 = 1'b1; x = 5'd2; k28 = 1'b0; end
      6'b101110: begin v6 = 1'b1; x = 5'd29; k28 = 1'b0; end
      6'b110000: begin v6 = 1'b1; x = 5'd28; k28 = 1'b1; end
      6'b110001: begin v6 = 1'b1; x = 5'd3; k28 = 1'b0; end
      6'b110010: begin v6 = 1'b1; x = 5'd19; k28 = 1'b0; end
      6'b110011: begin v6 = 1'b1; x = 5'd24; k28 = 1'b0; end
      6'b110100: begin v6 = 1'b1; x = 5'd11; k28 = 1'b0; end
      6'b110101: begin v6 = 1'b1; x = 5'd4; k28 = 1'b0; end
      6'b110110: begin v6 = 1'b1; x = 5'd27; k28 = 1'b0; end
      6'b111000: begin v6 = 1'b1; x = 5'd7; k28 = 1'b0; end
      6'b111001: begin v6 = 1'b1; x = 5'd8; k28 = 1'b0; end
      6'b111010: begin v6 = 1'b1; x = 5'd23; k28 = 1'b0; end
      default: begin v6 = 1'b0; x = 5'd0; k28 = 1'b0; end
    endcase
  end
  // K28's RD+ form complements the whole group, fghj included
  wire [3:0] f4 = (g6 == 6'b110000) ? ~g4 : g4;
  reg v4, a7; reg [2:0] y;
  always @* begin
    v4 = 1'b1; a7 = 1'b0; y = 3'd0;
    case (f4)
      4'b1011, 4'b0100: y = 3'd0;
      4'b1001:          y = 3'd1;
      4'b0101:          y = 3'd2;
      4'b1100, 4'b0011: y = 3'd3;
      4'b1101, 4'b0010: y = 3'd4;
      4'b1010:          y = 3'd5;
      4'b0110:          y = 3'd6;
      4'b1110, 4'b0001: y = 3'd7;
      4'b0111, 4'b1000: begin y = 3'd7; a7 = 1'b1; end
      default:          v4 = 1'b0;
    endcase
  end
  wire       kc   = k28 | (a7 & (x == 5'd23 || x == 5'd27 || x == 5'd29 || x == 5'd30));
  wire [7:0] cand = {y, x};
  wire [9:0] e_same, e_other;
  wire       r_same, r_other;
  cip_8b10b_enc1 #(.k28_5_only(k28_5_only)) u_same  (.rd_in(rd_in),  .k(kc), .din(cand),
                                                     .cg(e_same),  .rd_out(r_same));
  cip_8b10b_enc1 #(.k28_5_only(k28_5_only)) u_other (.rd_in(~rd_in), .k(kc), .din(cand),
                                                     .cg(e_other), .rd_out(r_other));
  wire ok_same  = v6 & v4 & (e_same  == cg);
  wire ok_other = v6 & v4 & (e_other == cg);
  assign cerr = ~(ok_same | ok_other);
  assign rerr = ~ok_same & ok_other;
  assign dout = cerr ? 8'h00 : cand;
  assign kout = cerr ? 1'b0 : kc;
  // 802.3 running disparity rules per sub-block
  wire [2:0] n6 = g6[0] + g6[1] + g6[2] + g6[3] + g6[4] + g6[5];
  wire [2:0] n4 = g4[0] + g4[1] + g4[2] + g4[3];
  wire r6 = ((n6 > 3) || (g6 == 6'b000111)) ? 1'b1
          : ((n6 < 3) || (g6 == 6'b111000)) ? 1'b0 : rd_in;
  assign rd_out = ((n4 > 2) || (g4 == 4'b0011)) ? 1'b1
                : ((n4 < 2) || (g4 == 4'b1100)) ? 1'b0 : r6;
endmodule
