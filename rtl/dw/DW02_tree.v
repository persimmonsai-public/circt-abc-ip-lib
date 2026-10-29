// DW02_tree -- Wallace-tree compressor.
//   OUT0 + OUT1 == sum of the num_inputs words of INPUT (mod 2^input_width).
// Which of the many valid (OUT0, OUT1) pairs comes out is implementation
// defined; this one is a carry-save reduction by rows of 3:2 compressors.
// verif_en only affects vendor simulation models and is ignored here.
module DW02_tree #(parameter num_inputs = 8, parameter input_width = 8,
                   parameter verif_en = 1) (
  input  [num_inputs*input_width-1:0] INPUT,
  output [input_width-1:0]            OUT0,
  output [input_width-1:0]            OUT1
);
  localparam integer W = input_width;
  // Rows of the reduction, num_inputs-1 steps of a 3:2 compressor: each
  // step folds one more input word into the (s, c) pair.
  wire [W-1:0] s [0:num_inputs];
  wire [W-1:0] c [0:num_inputs];
  assign s[0] = INPUT[W-1:0];
  assign c[0] = {W{1'b0}};
  genvar i;
  generate
    for (i = 1; i < num_inputs; i = i + 1) begin : g_row
      wire [W-1:0] x = INPUT[i*W +: W];
      wire [W-1:0] maj = (s[i-1] & c[i-1]) | (s[i-1] & x) | (c[i-1] & x);
      assign s[i] = s[i-1] ^ c[i-1] ^ x;
      assign c[i] = maj << 1;
    end
  endgenerate
  assign OUT0 = s[(num_inputs > 0) ? num_inputs-1 : 0];
  assign OUT1 = c[(num_inputs > 0) ? num_inputs-1 : 0];
endmodule
