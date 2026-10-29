// DW03_bictr_decode -- up/down counter with a one-hot decoded output.
//   reset : asynchronous, active low -> count = 0
//   load  : synchronous, active low  -> count = data (priority over cen)
//   cen   : count enable; up_dn = 1 counts up, 0 down (wrapping)
//   count_dec = 1 << count
//   tercnt: all ones counting up, zero counting down (as DW03_updn_ctr)
// Polarities and tercnt are library-defined. Interface: Synopsys's public
// DW03_bictr_decode_inst.v.
module DW03_bictr_decode #(parameter width = 8) (
  input  [width-1:0]        data,
  input                     up_dn,
  input                     load,
  input                     cen,
  input                     clk,
  input                     reset,
  output [(1<<width)-1:0]   count_dec,
  output                    tercnt
);
  reg [width-1:0] cnt;
  always @(posedge clk or negedge reset)
    if (!reset)     cnt <= {width{1'b0}};
    else if (!load) cnt <= data;
    else if (cen)   cnt <= up_dn ? cnt + 1'b1 : cnt - 1'b1;
  genvar i;
  generate for (i = 0; i < (1 << width); i = i + 1) begin : g_dec
    assign count_dec[i] = (cnt == i);
  end endgenerate
  assign tercnt = up_dn ? (&cnt) : ~(|cnt);
endmodule
