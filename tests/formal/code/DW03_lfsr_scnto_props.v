// Port-level properties of DW03_lfsr_scnto (flow/formal.py), from the
// contract in rtl/dw/DW03_lfsr_scnto.v's header, doc/families/code.md ("LFSR
// counters") and doc/ip/DW03_lfsr_scnto.md, not from the implementation:
//   C1 reset asynchronous, active low -> count = 0 (at once, and after it)
//   C2 load synchronous, active low -> count = data, priority over cen
//   C3 cen = 1: tercnt = 1 -> count returns to 0; otherwise count advances
//      one LFSR step (the documented next-state rule and polynomial);
//      cen = 0 (and no load): count holds
//   C4 tercnt = (count == count_to), count_to an LFSR state compared
//      directly: count_to[width-1:0] (the parameter)
//   C5 all ones is the lock-up state: the counter is there exactly when
//      all ones was loaded and no reset, other load, or count_to wrap since
//   C6 all-zeros is on the maximal cycle of 2^width - 1 states: from 0,
//      count is 0 again exactly after a count_to wrap or a multiple of
//      2^width - 1 steps (ghost position k; widths <= PMAX)
module DW03_lfsr_scnto_props #(parameter width = 8, parameter count_to = 8) (
  input [width-1:0] data, input load, cen, clk, reset,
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
  wire [width-1:0] CT = count_to[width-1:0];
  reg init = 1'b1;
  reg lk = 1'b0;                     // ghost: in the loaded lock-up state (C5)
  reg kv = 1'b1;                     // ghost position known (C6) ...
  reg [KW-1:0] k = 0;                // ... and its value, mod P
  wire tc = (count == CT);
  always @(posedge clk) begin
    init <= 1'b0;
    if (!reset)     begin lk <= 1'b0; kv <= 1'b1; k <= 0; end
    else if (!load) begin lk <= (data == ONES); kv <= (data == 0); k <= 0; end
    else if (cen && tc) begin lk <= 1'b0; kv <= 1'b1; k <= 0; end
    else if (cen)   k <= (k == P - 1) ? {KW{1'b0}} : k + 1'b1;
  end

  always @(posedge clk) begin
    assert(TAPS_OK);                                            // a width with a documented polynomial
    if (init) assume(!reset);                                   // start from reset
    if (!reset) assert(count == 0);                             // C1 (asynchronous)
    if (!init && reset) begin
      if (!$past(reset))     assert(count == 0);                // C1
      else if (!$past(load)) assert(count == $past(data));      // C2
      else if ($past(cen))   assert(count == ($past(tercnt) ? {width{1'b0}} : step($past(count)))); // C3
      else                   assert(count == $past(count));     // C3 hold
    end
    assert(tercnt == tc);                                       // C4
    if (reset) assert((count == ONES) == lk);                   // C5
    if (PCHK && reset && kv) assert((count == 0) == (k == 0)); // C6
    // reachability
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(tercnt)
          && $past(count) != 0 && count == 0);                  // wrap at count_to
    cover(reset && $past(reset) && $past(load) && $past(cen) && !$past(tercnt)
          && $past(count) != 0 && count != 0);                  // step
    cover(reset && $past(reset) && $past(load) && $past(cen) && count == ONES && !tc);  // lock-up held
    cover(reset && $past(reset) && !$past(load) && $past(cen) && $past(tercnt) && count == $past(data)
          && count != 0);                                       // load over the wrap
    // count_to is a state on the cycle from 0, so a full period back to 0
    // is not reachable here; instead: count_to reached by stepping from 0
    if (PCHK && width <= 4) cover(reset && kv && tc && k != 0);
  end
endmodule
