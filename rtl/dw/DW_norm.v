// DW_norm -- normalization of a fractional input.
//   The leading 1 of a is searched in the top srch_wind bits. If it is at
//   bit i, s = a_width-1-i and no_detect = 0; otherwise no_detect = 1 and
//   s = srch_wind - 1 (library-defined: the largest shift the window
//   allows).
//   b = a << s.
//   exp_adj = exp_offset + s (exp_ctr = 0) or exp_offset - s (exp_ctr = 1),
//   mod 2^exp_width; exp_offset is unsigned.
//   ovfl = the exact exp_adj does not fit exp_width unsigned bits (carry
//   out for exp_ctr = 0, negative for exp_ctr = 1).
module DW_norm #(parameter a_width = 8, parameter srch_wind = 8,
                 parameter exp_width = 4, parameter exp_ctr = 0) (
  input  [a_width-1:0]   a,
  input  [exp_width-1:0] exp_offset,
  output                 no_detect,
  output                 ovfl,
  output [a_width-1:0]   b,
  output [exp_width-1:0] exp_adj
);
  localparam integer SW = $clog2(srch_wind);          // srch_wind >= 2
  localparam integer XW = ((exp_width > SW) ? exp_width : SW) + 1;
  reg [SW-1:0] s;
  reg          nd;
  integer i;
  always @* begin
    s  = srch_wind - 1;
    nd = 1'b1;
    for (i = a_width - srch_wind; i < a_width; i = i + 1)   // highest 1 wins
      if (a[i]) begin
        s  = a_width - 1 - i;
        nd = 1'b0;
      end
  end
  assign b         = a << s;
  assign no_detect = nd;
  wire [XW-1:0] eo = exp_offset;
  wire [XW-1:0] sx = s;
  wire [XW-1:0] e  = (exp_ctr != 0) ? (eo - sx) : (eo + sx);
  assign exp_adj = e[exp_width-1:0];
  assign ovfl    = |e[XW-1:exp_width];
endmodule
