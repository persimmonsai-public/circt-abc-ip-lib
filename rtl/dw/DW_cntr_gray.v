// DW_cntr_gray -- Gray-code counter.
//   rst_n  : asynchronous, active low -> count = 0
//   init_n : synchronous, active low  -> count = 0
//   load_n : synchronous, active low  -> count = data (data is Gray coded)
//   cen    : count enable, active high: count advances one Gray step
// Priority: init_n, then load_n, then cen.
module DW_cntr_gray #(parameter width = 8) (
  input              clk,
  input              rst_n,
  input              init_n,
  input              load_n,
  input  [width-1:0] data,
  input              cen,
  output [width-1:0] count
);
  reg  [width-1:0] g;
  wire [width-1:0] g_inc;
  DW_inc_gray #(.width(width)) u_inc (.a(g), .ci(1'b1), .z(g_inc));
  always @(posedge clk or negedge rst_n)
    if (!rst_n)       g <= {width{1'b0}};
    else if (!init_n) g <= {width{1'b0}};
    else if (!load_n) g <= data;
    else if (cen)     g <= g_inc;
  assign count = g;
endmodule
