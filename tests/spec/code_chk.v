// Specification checkers for the combinational blocks of the coding family
// (doc/families/code.md). `ok` is proven constant 1 by SAT over all inputs,
// or checked by random simulation for configurations too wide to prove.
// DW_crc_p and DW_8b10b_unbal are additionally (or only) checked against
// Python references by flow/hooks/code_fam.py.

module DW04_par_gen_chk #(parameter width = 8, parameter par_type = 1) (
  input [width-1:0] datain, output ok);
  wire parity;
  DW04_par_gen #(width, par_type) dut (.datain(datain), .parity(parity));
  integer i, ones;
  always @* begin
    ones = 0;
    for (i = 0; i < width; i = i + 1) ones = ones + datain[i];
  end
  // data plus parity bit: even number of ones (par_type 0) / odd (1)
  assign ok = (((ones + parity) % 2) == (par_type != 0));
endmodule

// SECDED: generation pinned against an independently computed extended
// Hamming code; every single error corrected and every double error
// detected, over every data word and every error position.
module DW_ecc_chk #(parameter width = 8, parameter chkbits = 5, parameter synd_sel = 0) (
  input [width-1:0] d,
  input [$clog2(width + chkbits)-1:0] e1, e2,
  input [1:0] nerr,
  input correct_n, gcn,
  input [chkbits-1:0] junk,
  output ok);
  localparam integer R = chkbits - 1, CW = width + chkbits;
  // reference check bits: walk the Hamming positions, skipping powers of 2
  reg [R-1:0] hc; reg [16*width-1:0] posv; integer p, i, k;
  always @* begin
    hc = 0; posv = 0; i = 0;
    for (p = 3; p < (1 << R); p = p + 1)
      if ((p & (p - 1)) != 0 && i < width) begin
        posv[16*i +: 16] = p;
        for (k = 0; k < R; k = k + 1) if ((p >> k) & 1) hc[k] = hc[k] ^ d[i];
        i = i + 1;
      end
  end
  wire [chkbits-1:0] cref = {(^d) ^ (^hc), hc};
  // syndrome of one error at codeword index e: {1, position}
  function [chkbits-1:0] syn1(input integer e);
    begin
      if (e < width) syn1 = {1'b1, posv[16*e +: R]};
      else if (e - width < R) syn1 = {1'b1, {(R){1'b0}}} | (1 << (e - width));
      else syn1 = {1'b1, {(R){1'b0}}};
    end
  endfunction
  wire valid = (e1 < CW) && (e2 < CW) && (nerr <= 2) && (nerr != 2 || e1 != e2);
  wire [CW-1:0] flip = ((nerr >= 1) ? ({{(CW-1){1'b0}}, 1'b1} << e1) : {CW{1'b0}})
                     ^ ((nerr == 2) ? ({{(CW-1){1'b0}}, 1'b1} << e2) : {CW{1'b0}});
  wire [CW-1:0] rcv = {cref, d} ^ flip;
  wire [chkbits-1:0] sexp = ((nerr >= 1) ? syn1(e1) : {chkbits{1'b0}})
                          ^ ((nerr == 2) ? syn1(e2) : {chkbits{1'b0}});
  wire ged, gem; wire [width-1:0] gdo; wire [chkbits-1:0] gco;
  DW_ecc #(width, chkbits, synd_sel) u_gen (.gen(1'b1), .correct_n(gcn), .datain(d),
    .chkin(junk), .err_detect(ged), .err_multpl(gem), .dataout(gdo), .chkout(gco));
  wire red, rem; wire [width-1:0] rdo; wire [chkbits-1:0] rco;
  DW_ecc #(width, chkbits, synd_sel) u_rd (.gen(1'b0), .correct_n(correct_n),
    .datain(rcv[width-1:0]), .chkin(rcv[CW-1:width]),
    .err_detect(red), .err_multpl(rem), .dataout(rdo), .chkout(rco));
  wire [width-1:0]   rd_d = rcv[width-1:0];
  wire [chkbits-1:0] rd_c = rcv[CW-1:width];
  wire gen_ok = (gco == cref) && (gdo == d) && !ged && !gem;
  wire rd_ok =
    (nerr == 0) ? (!red && !rem && rdo == d && rco == (synd_sel ? {chkbits{1'b0}} : cref)) :
    (nerr == 1) ? (red && !rem && rdo == (correct_n ? rd_d : d) &&
                   rco == (synd_sel ? sexp : (correct_n ? rd_c : cref))) :
                  (red && rem && rdo == rd_d && rco == (synd_sel ? sexp : rd_c));
  assign ok = !valid || (gen_ok && rd_ok);
endmodule

// CRC: bit-serial reference over the polynomial (see DW_crc_p.v for the
// parameter meanings, all library-defined except the polynomial).
module DW_crc_p_chk #(parameter data_width = 16, parameter poly_size = 16,
                      parameter crc_cfg = 7, parameter bit_order = 3,
                      parameter poly_coef0 = 4129, parameter poly_coef1 = 0,
                      parameter poly_coef2 = 0, parameter poly_coef3 = 0) (
  input [data_width-1:0] data_in, input [poly_size-1:0] crc_in, output ok);
  localparam integer W = data_width, N = poly_size;
  wire crc_ok; wire [N-1:0] crc_out;
  DW_crc_p #(data_width, poly_size, crc_cfg, bit_order, poly_coef0, poly_coef1,
             poly_coef2, poly_coef3) dut (.data_in(data_in), .crc_in(crc_in),
                                          .crc_ok(crc_ok), .crc_out(crc_out));
  localparam [63:0] POLY = (64'd1 * poly_coef0) | ((64'd1 * poly_coef1) << 16)
                         | ((64'd1 * poly_coef2) << 32) | ((64'd1 * poly_coef3) << 48);
  reg [N-1:0] r, c, e;
  reg f;
  integer j, b, g, i;
  always @* begin
    g = (W % 8 == 0) ? 8 : W;
    r = (crc_cfg & 1) ? {N{1'b1}} : {N{1'b0}};
    for (j = 0; j < W; j = j + 1) begin
      case (bit_order)
        0: b = W - 1 - j;
        1: b = j;
        2: b = W - (j / g) * g - g + (j % g);
        default: b = (j / g) * g + g - 1 - (j % g);
      endcase
      f = r[N-1] ^ data_in[b];
      r = r << 1;
      if (f) r = r ^ POLY[N-1:0];
    end
    case ((crc_cfg >> 1) & 3)
      0: c = r;
      1: c = ~r;
      2: c = r ^ {32{2'b01}};
      default: c = r ^ {32{2'b10}};
    endcase
    for (i = 0; i < N; i = i + 1) e[i] = (bit_order == 1 || bit_order == 2) ? c[N-1-i] : c[i];
  end
  assign ok = (crc_out == e) && (crc_ok == (crc_in == e));
endmodule
