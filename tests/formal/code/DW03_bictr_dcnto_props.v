// Port-level properties of DW03_bictr_dcnto (flow/formal.py), from the
// contract in rtl/dw/DW03_bictr_dcnto.v's header, doc/families/code.md
// ("Binary counters") and doc/ip/DW03_bictr_dcnto.md, not from the
// implementation:
//   C1 reset asynchronous, active low -> count = 0 (at once, and after it)
//   C2 load synchronous, active low -> count = data, priority over cen
//   C3 cen = 1: up_dn = 1 counts up, 0 down, wrapping mod 2^width;
//      cen = 0 (and no load): count holds; no stop or wrap at count_to
//   C4 tercnt = (count == count_to), the input, whatever the direction
module DW03_bictr_dcnto_props #(parameter width = 8) (
  input [width-1:0] data, count_to, input up_dn, load, cen, clk, reset,
  input [width-1:0] count, input tercnt
);
  reg init = 1'b1;
  always @(posedge clk) init <= 1'b0;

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
    assert(tercnt == (count == count_to));                     // C4
    // reachability
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(tercnt)
          && $past(up_dn) && count == $past(count_to) + 1'b1); // counts on past count_to
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(tercnt)
          && !$past(up_dn) && count == $past(count_to) - 1'b1);
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(up_dn)
          && $past(count) == {width{1'b1}} && count == 0);     // wrap up
    cover(reset && $past(reset) && $past(load) && $past(cen) && !$past(up_dn)
          && $past(count) == 0 && count == {width{1'b1}});     // wrap down
    cover(reset && $past(reset) && !$past(load) && $past(cen) && count == $past(data)
          && $past(data) != $past(count) + 1'b1 && $past(data) != $past(count) - 1'b1);
    cover(reset && tercnt && count != 0);
  end
endmodule
