// DW01_add -- adder with carry in/out.
//   {CO, SUM} = A + B + CI
// Interface: public DesignWare instantiation template (DW01_add_inst.v).
// (Until 2026-10-27, commits 3eec52c..97b61d2, this line said "public
// DesignWare Building Block datasheet". That was a mislabel of the
// template: no datasheet was used. See doc/compatibility.md.)
// Implementation is original; the `+` is left to the synthesis flow, which
// picks the adder architecture (circt-abc: --set-adder-arch, default
// Brent-Kung).
module DW01_add #(parameter width = 8) (
  input  [width-1:0] A,
  input  [width-1:0] B,
  input              CI,
  output [width-1:0] SUM,
  output             CO
);
  assign {CO, SUM} = {1'b0, A} + {1'b0, B} + {{width{1'b0}}, CI};
endmodule
