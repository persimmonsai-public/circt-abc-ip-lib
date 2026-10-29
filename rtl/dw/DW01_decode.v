// DW01_decode -- binary to one-hot decoder: B[A] = 1, all other bits 0.
module DW01_decode #(parameter width = 3) (
  input  [width-1:0]        A,
  output [(1<<width)-1:0]   B
);
  assign B = {{((1<<width)-1){1'b0}}, 1'b1} << A;
endmodule
