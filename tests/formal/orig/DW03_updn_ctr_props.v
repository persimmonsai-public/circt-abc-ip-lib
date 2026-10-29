// Port-level properties of DW03_updn_ctr (flow/formal.py), from the
// contract in rtl/dw/DW03_updn_ctr.v's header, doc/compatibility.md
// ("polarities") and doc/ip/DW03_updn_ctr.md, not from the implementation:
//   C1 reset asynchronous, active low -> count = 0 (at once, and after it)
//   C2 load synchronous, active low -> count = data, priority over cen
//   C3 cen = 1: up_dn = 1 counts up, 0 down, wrapping mod 2^width;
//      cen = 0 (and no load): count holds
//   C4 tercnt = all ones counting up, zero counting down (combinational
//      from count and up_dn)
module DW03_updn_ctr_props #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset,
  input [width-1:0] count, input tercnt
);
  reg init = 1'b1;
  always @(posedge clk) init <= 1'b0;

  wire [width-1:0] ONES = {width{1'b1}};
  always @(posedge clk) begin
    if (init) assume(!reset);                                  // start from reset
    if (!reset) assert(count == 0);                            // C1 (asynchronous)
    if (!init && reset) begin
      if (!$past(reset))     assert(count == 0);               // C1
      else if (!$past(load)) assert(count == $past(data));     // C2
      else if ($past(cen))   assert(count == ($past(up_dn) ? $past(count) + 1'b1
                                                           : $past(count) - 1'b1)); // C3
      else                   assert(count == $past(count));    // C3 hold
    end
    assert(tercnt == (up_dn ? (count == ONES) : (count == 0))); // C4
    // reachability
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(up_dn)
          && $past(count) == ONES && count == 0);              // wrap up
    cover(reset && $past(reset) && $past(load) && $past(cen) && !$past(up_dn)
          && $past(count) == 0 && count == ONES);              // wrap down
    cover(reset && $past(reset) && !$past(load) && $past(cen) && count == $past(data)
          && $past(data) != $past(count) + 1'b1 && $past(data) != $past(count) - 1'b1);
    cover(reset && tercnt && up_dn);
    cover(reset && tercnt && !up_dn);
  end
endmodule
