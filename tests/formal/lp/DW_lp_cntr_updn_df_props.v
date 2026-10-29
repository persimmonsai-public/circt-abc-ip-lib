// Port-level properties of DW_lp_cntr_updn_df (flow/formal.py), from the contract
// in rtl/dw/DW_lp_cntr_updn_df.v's header, doc/families/lp.md (library-defined rows
// "counting", "term_count_n", "rst_mode") and doc/ip/DW_lp_cntr_updn_df.md, not from
// the implementation:
//   C1 rst_mode 0: rst_n asynchronous (count = 0 at once); 1: synchronous;
//      both active low, count resets to 0
//   C2 ld_n = 0 loads ld_count (synchronous, over enable)
//   C3 enable = 1 counts by 1, up_dn = 1 up, 0 down, wrapping mod 2^width;
//      otherwise count holds; term_val never stops or reloads the count
//   C4 reg_trmcnt = 0: term_count_n = (count != term_val), combinational
//   C5 reg_trmcnt = 1: term_count_n is a register loaded at each edge with
//      the compare of the next count and the current term_val, 1 after reset
module DW_lp_cntr_updn_df_props #(parameter width = 8, parameter rst_mode = 0,
                          parameter reg_trmcnt = 0) (
  input clk, rst_n, enable, up_dn, ld_n, input [width-1:0] ld_count, term_val,
  input [width-1:0] count, input term_count_n
);
  reg init = 1'b1;
  always @(posedge clk) init <= 1'b0;
  wire areset = (rst_mode == 0) && !rst_n;                     // C1: async reset active now

  always @(posedge clk) begin
    if (init) assume(!rst_n);                                  // start from reset
    if (areset) begin                                          // C1 (asynchronous)
      assert(count == 0);
      if (reg_trmcnt != 0) assert(term_count_n);               // C5: 1 in reset
    end
    if (!init && !areset) begin
      if (!$past(rst_n)) begin                                 // C1
        assert(count == 0);
        if (reg_trmcnt != 0) assert(term_count_n);             // C5: 1 after reset
      end else begin
        if (!$past(ld_n))        assert(count == $past(ld_count));  // C2
        else if ($past(enable))  assert(count == ($past(up_dn) ? $past(count) + 1'b1 : $past(count) - 1'b1)); // C3
        else                     assert(count == $past(count));     // C3 hold
        if (reg_trmcnt != 0) assert(term_count_n == (count != $past(term_val))); // C5
      end
    end
    if (reg_trmcnt == 0) assert(term_count_n == (count != term_val)); // C4
    // reachability
    cover(rst_n && $past(rst_n) && $past(ld_n) && $past(enable)
          && $past(count) == {width{1'b1}} && count == 0);    // wrap
    cover(rst_n && $past(rst_n) && !$past(ld_n) && $past(enable)
          && count == $past(ld_count) && count != $past(count) + 1'b1 && count != $past(count) - 1'b1);
    cover(rst_n && $past(rst_n) && !term_count_n && $past(enable) && $past(ld_n));
    cover(rst_n && $past(rst_n) && !term_count_n && $past(!term_count_n) && $past(enable)
          && $past(ld_n) && count != $past(count));          // flag follows a moving term_val
    cover(!rst_n && $past(rst_n) && $past(count) != 0);      // reset from a non-zero count
    cover(rst_n && $past(rst_n) && $past(ld_n) && $past(enable) && !$past(up_dn)
          && $past(count) == 0 && count == {width{1'b1}});     // wrap down
  end
endmodule
