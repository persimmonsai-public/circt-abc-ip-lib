// cip_fp_lzc -- leading-zero count (internal helper of the DW_fp_* family).
//   cnt = number of zeros above the most significant 1 of a; a == 0 gives W.
module cip_fp_lzc #(parameter W = 8, parameter CW = 4) (
  input  [W-1:0]  a,
  output [CW-1:0] cnt
);
  reg [CW-1:0] c;
  integer i;
  always @* begin
    c = W;
    for (i = 0; i < W; i = i + 1)
      if (a[i]) c = W - 1 - i;
  end
  assign cnt = c;
endmodule
