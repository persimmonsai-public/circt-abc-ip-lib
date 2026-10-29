// DW01_prienc -- priority encoder.
//   INDEX = 1 + (position of the most-significant 1 in A), or 0 if A == 0.
module DW01_prienc #(parameter A_width = 8, parameter INDEX_width = 4) (
  input  [A_width-1:0]     A,
  output [INDEX_width-1:0] INDEX
);
  reg [INDEX_width-1:0] idx;
  integer i;
  always @* begin
    idx = {INDEX_width{1'b0}};
    for (i = 0; i < A_width; i = i + 1)
      if (A[i]) idx = i + 1;
  end
  assign INDEX = idx;
endmodule
