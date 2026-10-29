// Port-level properties of DW03_lfsr_updn (flow/formal.py), from the
// contract in rtl/dw/DW03_lfsr_updn.v's header, doc/families/code.md ("LFSR
// counters") and doc/ip/DW03_lfsr_updn.md, not from the implementation:
//   C1 reset asynchronous, active low -> count = 0 (at once, and after it)
//   C2 cen = 1, updn = 1: count advances one LFSR step (the documented
//      next-state rule and polynomial); cen = 0: count holds
//   C3 cen = 1, updn = 0: one step backwards, the exact inverse: stepping
//      the new count forwards gives the old one
//   C4 tercnt: counting up, on {1, 0...0} (whose successor is 0); counting
//      down, on 0
//   C5 there is no load, so the lock-up state (all ones) is never entered
//   C6 all-zeros is on the maximal cycle of 2^width - 1 states: count is 0
//      exactly when the net number of steps since reset is a multiple of
//      2^width - 1 (ghost position k; widths <= PMAX)
module DW03_lfsr_updn_props #(parameter width = 8) (
  input updn, cen, clk, reset,
  input [width-1:0] count, input tercnt
);
  localparam integer PMAX = 4;

  // The documented LFSR step (doc/families/code.md "LFSR counters"):
  // Fibonacci, XNOR feedback, next = {q[w-2:0], XNOR(taps)}; width 1
  // toggles. Taps: the library's polynomial table (rtl/dw/cip_lfsr_next.v,
  // as the family page directs), transcribed here as tap numbers 1..width
  // for the widths these properties are run at; other widths: no taps
  // (TAPS_OK = 0 fails the elaboration-time check below).
  function [width-1:0] tapmask(input integer w);
    integer t1, t2, t3, t4;
    begin
      t1 = 0; t2 = 0; t3 = 0; t4 = 0;
      case (w)
         1: begin t1 = 1; end
         2: begin t1 = 2; t2 = 1; end
         3: begin t1 = 3; t2 = 2; end
         4: begin t1 = 4; t2 = 3; end
         5: begin t1 = 5; t2 = 3; end
         6: begin t1 = 6; t2 = 5; end
         7: begin t1 = 7; t2 = 6; end
         8: begin t1 = 8; t2 = 7; t3 = 6; t4 = 1; end
        13: begin t1 = 13; t2 = 12; t3 = 11; t4 = 8; end
        16: begin t1 = 16; t2 = 15; t3 = 13; t4 = 4; end
        32: begin t1 = 32; t2 = 31; t3 = 30; t4 = 10; end
      endcase
      tapmask = 0;
      if (t1) tapmask[t1-1] = 1'b1;
      if (t2) tapmask[t2-1] = 1'b1;
      if (t3) tapmask[t3-1] = 1'b1;
      if (t4) tapmask[t4-1] = 1'b1;
    end
  endfunction
  localparam [width-1:0] TM = tapmask(width);
  localparam TAPS_OK = TM[width-1];          // the top tap is always width
  function [width-1:0] step(input [width-1:0] q);
    begin
      if (width == 1) step = ~q;
      else            step = (q << 1) | {{(width-1){1'b0}}, ~^(q & TM)};
    end
  endfunction
  // maximal length: 0 is on the cycle of P = 2^width - 1 states; checked
  // with a ghost position k (mod P) at small widths, where it proves
  localparam integer P = (1 << width) - 1;
  localparam PCHK = (width >= 2) && (width <= PMAX);
  localparam integer KW = (width >= 2 && width <= 16) ? width : 1;
  wire [width-1:0] ONES = {width{1'b1}};

  wire [width-1:0] TUP = {1'b1, {(width-1){1'b0}}};
  reg init = 1'b1;
  reg [KW-1:0] k = 0;                // ghost position, mod P (C6)
  always @(posedge clk) begin
    init <= 1'b0;
    if (!reset)     k <= 0;
    else if (cen)   k <= updn ? ((k == P - 1) ? {KW{1'b0}} : k + 1'b1)
                          : ((k == 0) ? P - 1 : k - 1'b1);
  end

  always @(posedge clk) begin
    assert(TAPS_OK);                                            // a width with a documented polynomial
    assert(step(TUP) == 0);                                     // C4: the contract is consistent
    if (init) assume(!reset);                                   // start from reset
    if (!reset) assert(count == 0);                             // C1 (asynchronous)
    if (!init && reset) begin
      if (!$past(reset))             assert(count == 0);        // C1
      else if ($past(cen) && $past(updn)) assert(count == step($past(count))); // C2
      else if ($past(cen))           assert(step(count) == $past(count));      // C3
      else                           assert(count == $past(count));            // C2 hold
    end
    assert(tercnt == (updn ? (count == TUP) : (count == 0)));   // C4
    if (width >= 2) assert(count != ONES);                      // C5
    if (PCHK && reset) assert((count == 0) == (k == 0));        // C6
    // reachability
    cover(reset && $past(reset) && $past(cen) && !$past(updn) && $past(count) == 0
          && count == TUP);                                     // backwards wrap through 0
    cover(reset && $past(reset) && $past(cen) && $past(updn) && $past(tercnt) && count == 0);
    cover(reset && tercnt && !updn && $past(count) != 0);
    if (PCHK && width <= 4) cover(reset && $past(reset) && count == 0 && $past(count) != 0
                                  && $past(updn));              // full period forwards
  end
endmodule
