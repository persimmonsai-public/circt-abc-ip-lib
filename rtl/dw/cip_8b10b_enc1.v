// cip_8b10b_enc1 -- one byte of 8b/10b encoding (internal helper of
// DW_8b10b_enc / _dec / _unbal; no vendor name).
//   Tables: IEEE 802.3 clause 36 (5b/6b and 3b/4b sub-blocks, running
//   disparity rules, D.x.A7 selection, the 12 special code-groups K28.0-7,
//   K23.7, K27.7, K29.7, K30.7).
//   din = HGFEDCBA (A = bit 0); cg = abcdei fghj with a = cg[9] (the bit
//   sent first) -- this bit placement is library-defined.
//   rd_in / rd_out: running disparity before / after, 0 = RD-, 1 = RD+.
//   k = 1 with din not one of the 12 special characters: encoded as the
//   data character (library-defined). k28_5_only = 1: k = 1 always sends
//   K28.5, whatever din is.
module cip_8b10b_enc1 #(parameter k28_5_only = 0) (
  input        rd_in,
  input        k,
  input  [7:0] din,
  output [9:0] cg,
  output       rd_out
);
  wire [7:0] b = (k28_5_only != 0 && k) ? 8'hBC : din;
  wire [4:0] x = b[4:0];
  wire [2:0] y = b[7:5];
  wire kv = k && ((x == 5'd28) ||
                  (y == 3'd7 && (x == 5'd23 || x == 5'd27 || x == 5'd29 || x == 5'd30)));
  // 5b/6b, RD- column; c6: the RD+ form is the complement; u6: unbalanced
  reg [5:0] s6; reg c6, u6;
  always @* begin
    s6 = 6'b000000; c6 = 1'b0; u6 = 1'b0;
    case (x)
      5'd0 : begin s6 = 6'b100111; c6 = 1'b1; u6 = 1'b1; end
      5'd1 : begin s6 = 6'b011101; c6 = 1'b1; u6 = 1'b1; end
      5'd2 : begin s6 = 6'b101101; c6 = 1'b1; u6 = 1'b1; end
      5'd3 : begin s6 = 6'b110001; c6 = 1'b0; u6 = 1'b0; end
      5'd4 : begin s6 = 6'b110101; c6 = 1'b1; u6 = 1'b1; end
      5'd5 : begin s6 = 6'b101001; c6 = 1'b0; u6 = 1'b0; end
      5'd6 : begin s6 = 6'b011001; c6 = 1'b0; u6 = 1'b0; end
      5'd7 : begin s6 = 6'b111000; c6 = 1'b1; u6 = 1'b0; end
      5'd8 : begin s6 = 6'b111001; c6 = 1'b1; u6 = 1'b1; end
      5'd9 : begin s6 = 6'b100101; c6 = 1'b0; u6 = 1'b0; end
      5'd10: begin s6 = 6'b010101; c6 = 1'b0; u6 = 1'b0; end
      5'd11: begin s6 = 6'b110100; c6 = 1'b0; u6 = 1'b0; end
      5'd12: begin s6 = 6'b001101; c6 = 1'b0; u6 = 1'b0; end
      5'd13: begin s6 = 6'b101100; c6 = 1'b0; u6 = 1'b0; end
      5'd14: begin s6 = 6'b011100; c6 = 1'b0; u6 = 1'b0; end
      5'd15: begin s6 = 6'b010111; c6 = 1'b1; u6 = 1'b1; end
      5'd16: begin s6 = 6'b011011; c6 = 1'b1; u6 = 1'b1; end
      5'd17: begin s6 = 6'b100011; c6 = 1'b0; u6 = 1'b0; end
      5'd18: begin s6 = 6'b010011; c6 = 1'b0; u6 = 1'b0; end
      5'd19: begin s6 = 6'b110010; c6 = 1'b0; u6 = 1'b0; end
      5'd20: begin s6 = 6'b001011; c6 = 1'b0; u6 = 1'b0; end
      5'd21: begin s6 = 6'b101010; c6 = 1'b0; u6 = 1'b0; end
      5'd22: begin s6 = 6'b011010; c6 = 1'b0; u6 = 1'b0; end
      5'd23: begin s6 = 6'b111010; c6 = 1'b1; u6 = 1'b1; end
      5'd24: begin s6 = 6'b110011; c6 = 1'b1; u6 = 1'b1; end
      5'd25: begin s6 = 6'b100110; c6 = 1'b0; u6 = 1'b0; end
      5'd26: begin s6 = 6'b010110; c6 = 1'b0; u6 = 1'b0; end
      5'd27: begin s6 = 6'b110110; c6 = 1'b1; u6 = 1'b1; end
      5'd28: begin s6 = 6'b001110; c6 = 1'b0; u6 = 1'b0; end
      5'd29: begin s6 = 6'b101110; c6 = 1'b1; u6 = 1'b1; end
      5'd30: begin s6 = 6'b011110; c6 = 1'b1; u6 = 1'b1; end
      5'd31: begin s6 = 6'b101011; c6 = 1'b1; u6 = 1'b1; end
    endcase
  end
  wire [5:0] g6  = (rd_in & c6) ? ~s6 : s6;
  wire       rd1 = rd_in ^ u6;
  // 3b/4b; D.x.A7 replaces D.x.P7 where P7 would make a run of five
  wire alt = (y == 3'd7) && ((!rd1 && (x == 5'd17 || x == 5'd18 || x == 5'd20)) ||
                             ( rd1 && (x == 5'd11 || x == 5'd13 || x == 5'd14)));
  reg [3:0] s4; reg c4, u4;
  always @* begin
    s4 = 4'b0000; c4 = 1'b0; u4 = 1'b0;
    case (y)
      3'd0: begin s4 = 4'b1011; c4 = 1'b1; u4 = 1'b1; end
      3'd1: begin s4 = 4'b1001; end
      3'd2: begin s4 = 4'b0101; end
      3'd3: begin s4 = 4'b1100; c4 = 1'b1; end
      3'd4: begin s4 = 4'b1101; c4 = 1'b1; u4 = 1'b1; end
      3'd5: begin s4 = 4'b1010; end
      3'd6: begin s4 = 4'b0110; end
      default: begin s4 = alt ? 4'b0111 : 4'b1110; c4 = 1'b1; u4 = 1'b1; end
    endcase
  end
  wire [3:0] g4 = (rd1 & c4) ? ~s4 : s4;
  // special characters: RD- code-group, complemented whole for RD+
  reg [3:0] k4; reg kflip;
  always @* begin
    k4 = 4'b1000; kflip = 1'b0;          // K23.7, K27.7, K29.7, K30.7: fghj = 1000
    if (x == 5'd28)
      case (y)
        3'd0: begin k4 = 4'b0100; kflip = 1'b0; end
        3'd1: begin k4 = 4'b1001; kflip = 1'b1; end
        3'd2: begin k4 = 4'b0101; kflip = 1'b1; end
        3'd3: begin k4 = 4'b0011; kflip = 1'b1; end
        3'd4: begin k4 = 4'b0010; kflip = 1'b0; end
        3'd5: begin k4 = 4'b1010; kflip = 1'b1; end
        3'd6: begin k4 = 4'b0110; kflip = 1'b1; end
        default: begin k4 = 4'b1000; kflip = 1'b0; end
      endcase
  end
  wire [9:0] kn = {(x == 5'd28) ? 6'b001111 : s6, k4};
  assign cg     = kv ? (rd_in ? ~kn : kn) : {g6, g4};
  assign rd_out = kv ? (rd_in ^ kflip) : (rd1 ^ u4);
endmodule
