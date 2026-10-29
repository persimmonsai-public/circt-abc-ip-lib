// DW_thermdec -- binary to thermometer decoder.
//   b[i] = en & (i <= a): a = k lights the k+1 low bits. en = 0 clears b.
//   (The exact fill rule is not public; see doc/compatibility.md.)
module DW_thermdec #(parameter width = 3) (
  input                    en,
  input  [width-1:0]       a,
  output [(1<<width)-1:0]  b
);
  localparam integer N = 1 << width;
  // ones in [a:0] = ~({N{1}} << (a+1)), written to avoid the a+1 overflow
  wire [N-1:0] fill = ~(({N{1'b1}} << a) << 1);
  assign b = en ? fill : {N{1'b0}};
endmodule
