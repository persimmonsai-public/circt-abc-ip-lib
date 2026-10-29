// DW_minmax -- minimum/maximum of num_inputs words.
//   min_max = 0: minimum; 1: maximum.  tc = 1: words are two's complement.
//   value = the selected word; index = its position (word i is
//   a[i*width +: width]). Ties go to the lowest index (not specified
//   publicly).
module DW_minmax #(parameter width = 8, parameter num_inputs = 4) (
  input  [num_inputs*width-1:0]                         a,
  input                                                 tc,
  input                                                 min_max,
  output [width-1:0]                                    value,
  output [((num_inputs > 1) ? $clog2(num_inputs) : 1)-1:0] index
);
  localparam integer IW = (num_inputs > 1) ? $clog2(num_inputs) : 1;
  reg [width-1:0] v;
  reg [IW-1:0]    idx;
  reg             better;
  integer i;
  always @* begin
    v   = a[width-1:0];
    idx = {IW{1'b0}};
    for (i = 1; i < num_inputs; i = i + 1) begin
      if (tc)
        better = min_max ? ($signed(a[i*width +: width]) > $signed(v))
                         : ($signed(a[i*width +: width]) < $signed(v));
      else
        better = min_max ? (a[i*width +: width] > v) : (a[i*width +: width] < v);
      if (better) begin
        v   = a[i*width +: width];
        idx = i;
      end
    end
  end
  assign value = v;
  assign index = idx;
endmodule
