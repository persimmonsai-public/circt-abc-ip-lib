// DW_ecc -- SECDED error checking and correction (generate / check).
//   Code (library-defined): extended Hamming. With R = chkbits-1:
//     data bit i sits at Hamming position pos(i) = the (i+1)-th integer >= 3
//       that is not a power of two (3, 5, 6, 7, 9, ...);
//     check bit k < R = XOR of the data bits whose pos has bit k set
//       (it covers position 2**k);
//     check bit R = XOR of all data bits and check bits 0..R-1 (overall
//       even parity of the codeword).
//     This needs width <= 2**R - R - 1 = 2**(chkbits-1) - chkbits, the
//     public legal-range limit.
//   gen = 1: chkout = the check bits of datain; dataout = datain; no flags.
//   gen = 0: syndrome s = {total parity of datain and chkin,
//                          recomputed check bits 0..R-1 ^ chkin[R-1:0]}
//     err_detect = (s != 0)
//     err_multpl = err_detect and not correctable. Correctable (a single
//       error) = s[R] = 1 and s[R-1:0] is 0 (bit R), a power of two (check
//       bit k) or the position of a data bit. Otherwise (double error, or
//       odd parity pointing at an unused position) it is a multiple error.
//     correct_n = 0 and correctable: the erroneous bit is flipped back in
//       dataout (data bit) or in chkout (check bit, when synd_sel = 0).
//     synd_sel = 0: chkout = chkin (corrected as above); 1: chkout = s.
// Interface: Synopsys's public DW_ecc_inst.v / _inst.vhd (generics width,
// chkbits, synd_sel); port meanings from chisel-chipware's CW_ecc table.
module DW_ecc #(parameter width = 32, parameter chkbits = 7, parameter synd_sel = 0) (
  input                gen,
  input                correct_n,
  input  [width-1:0]   datain,
  input  [chkbits-1:0] chkin,
  output               err_detect,
  output               err_multpl,
  output [width-1:0]   dataout,
  output [chkbits-1:0] chkout
);
  localparam integer R = chkbits - 1;
  wire [16*width-1:0] pos;
  wire [width-1:0]    dm;
  wire [R-1:0]        h;
  wire [R:0]          cm;
  genvar i, k;
  generate for (i = 0; i < width; i = i + 1) begin : g_pos
    // number of powers of two below pos(i): count of t with 2**t-t-1 <= i
    localparam integer M = 2 + (i >= 1) + (i >= 4) + (i >= 11) + (i >= 26) + (i >= 57)
                         + (i >= 120) + (i >= 247) + (i >= 502) + (i >= 1013)
                         + (i >= 2036) + (i >= 4083) + (i >= 8178) + (i >= 16369);
    localparam [15:0] PV = i + 1 + M;
    assign pos[16*i +: 16] = PV;
  end endgenerate
  generate for (k = 0; k < R; k = k + 1) begin : g_chk
    wire [width-1:0] m;
    for (i = 0; i < width; i = i + 1) begin : g_m
      assign m[i] = pos[16*i + k];
    end
    assign h[k] = ^(datain & m);
  end endgenerate
  wire [chkbits-1:0] gchk = {(^datain) ^ (^h), h};
  wire [R-1:0]       sh   = h ^ chkin[R-1:0];
  wire               sp   = (^datain) ^ (^chkin);
  wire [chkbits-1:0] syn  = {sp, sh};
  generate for (i = 0; i < width; i = i + 1) begin : g_dm
    assign dm[i] = (pos[16*i +: 16] == sh);
  end endgenerate
  generate for (k = 0; k < R; k = k + 1) begin : g_cm
    assign cm[k] = (sh == (1 << k));
  end endgenerate
  assign cm[R] = (sh == 0);
  wire any  = |syn;
  wire corr = sp & ((|dm) | (|cm));
  wire fix  = ~gen & ~correct_n & corr;
  assign err_detect = ~gen & any;
  assign err_multpl = ~gen & any & ~corr;
  assign dataout = gen ? datain : (datain ^ (dm & {width{fix}}));
  assign chkout  = gen ? gchk
                 : (synd_sel != 0) ? syn
                 : (chkin ^ (cm & {chkbits{fix}}));
endmodule
