// DW01_csa -- carry-save adder (3:2 compressor row).
//   sum   = a ^ b ^ c                    (bitwise)
//   carry = {maj(a,b,c)[width-2:0], ci}  (already shifted one place)
//   co    = maj(a,b,c)[width-1]
// so that  a + b + c + ci == sum + carry + (co << width).
module DW01_csa #(parameter width = 8) (
  input  [width-1:0] a,
  input  [width-1:0] b,
  input  [width-1:0] c,
  input              ci,
  output [width-1:0] carry,
  output [width-1:0] sum,
  output             co
);
  wire [width-1:0] maj = (a & b) | (a & c) | (b & c);
  assign sum = a ^ b ^ c;
  generate
    if (width == 1) begin : g_w1
      assign carry = ci;
    end else begin : g_wn
      assign carry = {maj[width-2:0], ci};
    end
  endgenerate
  assign co = maj[width-1];
endmodule
