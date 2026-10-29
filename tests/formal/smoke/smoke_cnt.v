// Toolchain smoke test (not a library block): a mod-10 counter and its
// properties, proven by every engine the formal flow relies on.
module smoke_cnt (input clk, input rst_n, input en, output reg [3:0] q);
  always @(posedge clk)
    if (!rst_n) q <= 4'd0; else if (en) q <= (q == 4'd9) ? 4'd0 : q + 4'd1;
`ifdef FORMAL
  reg init = 1'b1;
  always @(posedge clk) begin
    init <= 1'b0;
    if (init) assume(!rst_n);
    if (!init) begin
      assert(q <= 4'd9);
      if ($past(rst_n) && $past(en) && $past(q) == 4'd9) assert(q == 4'd0);
    end
    cover(q == 4'd9);
  end
`endif
endmodule
