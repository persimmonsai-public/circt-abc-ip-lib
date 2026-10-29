// DW04_shad_reg -- system register with an optional scannable shadow register.
//   sys_out: datain registered on the rising edge of sys_clk.
//   bld_shad_reg = 1: a shadow register on shad_clk. With SE = 0 it
//     captures sys_out; with SE = 1 it shifts toward the MSB, taking SI
//     into bit 0. SO = shad_out[width-1] (MSB first) in both modes.
//   bld_shad_reg = 0: no shadow register; shad_out and SO are 0.
//   reset: asynchronous, active low, clears both registers.
module DW04_shad_reg #(parameter width = 8, parameter bld_shad_reg = 1) (
  input  [width-1:0] datain,
  input              sys_clk,
  input              shad_clk,
  input              reset,
  input              SI,
  input              SE,
  output [width-1:0] sys_out,
  output [width-1:0] shad_out,
  output             SO
);
  reg [width-1:0] sys_q;
  always @(posedge sys_clk or negedge reset)
    if (!reset) sys_q <= {width{1'b0}};
    else        sys_q <= datain;
  assign sys_out = sys_q;

  generate
    if (bld_shad_reg != 0) begin : g_shad
      reg  [width-1:0] shad_q;
      wire [width:0]   sh = {shad_q, SI};
      always @(posedge shad_clk or negedge reset)
        if (!reset)  shad_q <= {width{1'b0}};
        else if (SE) shad_q <= sh[width-1:0];
        else         shad_q <= sys_q;
      assign shad_out = shad_q;
      assign SO       = shad_q[width-1];
    end else begin : g_none
      assign shad_out = {width{1'b0}};
      assign SO       = 1'b0;
    end
  endgenerate
endmodule
