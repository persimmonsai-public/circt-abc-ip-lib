// DW02_sum -- vector adder.  SUM = sum of num_inputs words of INPUT
// (word i is INPUT[i*input_width +: input_width]), mod 2^input_width.
module DW02_sum #(parameter num_inputs = 8, parameter input_width = 8) (
  input  [num_inputs*input_width-1:0] INPUT,
  output [input_width-1:0]            SUM
);
  reg [input_width-1:0] s;
  integer i;
  always @* begin
    s = {input_width{1'b0}};
    for (i = 0; i < num_inputs; i = i + 1)
      s = s + INPUT[i*input_width +: input_width];
  end
  assign SUM = s;
endmodule
