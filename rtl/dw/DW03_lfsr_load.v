// DW03_lfsr_load -- LFSR counter with a parallel load.
//   reset : asynchronous, active low -> count = 0
//   load  : synchronous, active low  -> count = data (priority over cen)
//   cen   : count enable, active high: count advances one LFSR step
// The LFSR (polynomials, XNOR feedback, shift direction) is library-defined;
// see cip_lfsr_next.v and doc/families/code.md. Loading all ones (the
// lock-up state) stops the counter there. Interface: Synopsys's public
// DW03_lfsr_load_inst.v template.
module DW03_lfsr_load #(parameter width = 8) (
  input  [width-1:0] data,
  input              load,
  input              cen,
  input              clk,
  input              reset,
  output [width-1:0] count
);
  reg  [width-1:0] cnt;
  wire [width-1:0] nxt, prv;
  cip_lfsr_next #(.width(width)) u_step (.q(cnt), .up(nxt), .dn(prv));
  always @(posedge clk or negedge reset)
    if (!reset)     cnt <= {width{1'b0}};
    else if (!load) cnt <= data;
    else if (cen)   cnt <= nxt;
  assign count = cnt;
endmodule
