// Port-level properties of DW_cntr_gray (flow/formal.py), from the
// contract in rtl/dw/DW_cntr_gray.v's header, doc/compatibility.md
// ("data coding") and doc/ip/DW_cntr_gray.md, not from the implementation:
//   C1 rst_n asynchronous, active low -> count = 0 (at once, and after it)
//   C2 priority init_n, then load_n, then cen: init_n = 0 -> count = 0;
//      load_n = 0 -> count = data, Gray coded, loaded as is
//   C3 cen = 1: count advances one Gray step: count = gray(bin(count) + 1),
//      wrapping from the last Gray code back to 0; cen = 0: count holds
//   C4 (follows from C3, checked on its own) a Gray step changes exactly
//      one bit
module DW_cntr_gray_props #(parameter width = 8) (
  input clk, rst_n, init_n, load_n, input [width-1:0] data, input cen,
  input [width-1:0] count
);
  reg init = 1'b1;
  always @(posedge clk) init <= 1'b0;

  function [width-1:0] g2b(input [width-1:0] g);              // Gray -> binary
    integer i;
    begin
      g2b[width-1] = g[width-1];
      for (i = width - 2; i >= 0; i = i - 1) g2b[i] = g2b[i+1] ^ g[i];
    end
  endfunction
  function [width-1:0] b2g(input [width-1:0] b);              // binary -> Gray
    b2g = b ^ (b >> 1);
  endfunction
  reg  [width-1:0] pc = 0;                                     // count one edge ago
  reg  pstep = 1'b0, pstep2 = 1'b0;                            // a Gray step was due at the last edge
  wire stepped = !init && rst_n && pstep;
  always @(posedge clk) begin
    pc <= count; pstep <= rst_n && init_n && load_n && cen; pstep2 <= stepped;
  end
  wire [width-1:0] diff = count ^ pc;

  always @(posedge clk) begin
    if (init) assume(!rst_n);                                  // start from reset
    if (!rst_n) assert(count == 0);                            // C1 (asynchronous)
    if (!init && rst_n) begin
      if (!$past(rst_n))       assert(count == 0);             // C1
      else if (!$past(init_n)) assert(count == 0);             // C2
      else if (!$past(load_n)) assert(count == $past(data));   // C2
      else if ($past(cen))     assert(count == b2g(g2b(pc) + 1'b1)); // C3
      else                     assert(count == pc);            // C3 hold
    end
    if (stepped) assert(diff != 0 && (diff & (diff - 1'b1)) == 0);   // C4
    // reachability
    cover(stepped && pc == b2g({width{1'b1}}) && count == 0);  // wrap
    cover(stepped && pstep2 && g2b(count) == 3);
    cover(rst_n && $past(rst_n) && !$past(init_n) && !$past(load_n) && $past(data) != 0);
    cover(rst_n && $past(rst_n) && $past(init_n) && !$past(load_n) && $past(cen)
          && $past(data) != b2g(g2b(pc) + 1'b1) && count == $past(data));
  end
endmodule
