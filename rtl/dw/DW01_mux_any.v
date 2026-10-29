// DW01_mux_any -- universal multiplexer.
//   MUX = A[SEL*MUX_width +: MUX_width]; bits of a selected word that lie
//   beyond A_width (a partial last word, or SEL past the end) read as 0.
// bal_str (balanced-structure hint) is accepted and ignored.
module DW01_mux_any #(parameter A_width = 8, parameter SEL_width = 2,
                      parameter MUX_width = 2, parameter bal_str = 0) (
  input  [A_width-1:0]   A,
  input  [SEL_width-1:0] SEL,
  output [MUX_width-1:0] MUX
);
  localparam integer NWORDS = (A_width + MUX_width - 1) / MUX_width;
  localparam integer PADW   = NWORDS * MUX_width;
  wire [PADW-1:0] a_pad = {{(PADW-A_width+1){1'b0}}, A} ;
  reg  [MUX_width-1:0] m;
  integer i;
  always @* begin
    m = {MUX_width{1'b0}};
    for (i = 0; i < NWORDS; i = i + 1)
      if (SEL == i) m = a_pad[i*MUX_width +: MUX_width];
  end
  assign MUX = m;
endmodule
