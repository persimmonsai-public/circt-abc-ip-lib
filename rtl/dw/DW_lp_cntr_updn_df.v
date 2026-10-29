// DW_lp_cntr_updn_df -- loadable counter with a dynamic terminal-count flag.
//   ld_n = 0: count <= ld_count (synchronous, priority over enable).
//   enable = 1: count counts up (up_dn = 1) or down (up_dn = 0) by 1, mod 2^width.
//   Otherwise count holds. The count wraps; term_val does not stop or
//   reload it, it only sets the flag.
//   term_count_n = 0 when count == term_val. reg_trmcnt = 0: a
//   combinational compare. reg_trmcnt = 1: a register loaded at every edge
//   with the compare of the next count against the current term_val, so
//   it matches the combinational flag one cycle later only if term_val is
//   unchanged; 1 after reset.
//   rst_mode = 0: asynchronous, 1: synchronous rst_n (active low); reset
//   clears count to 0.
module DW_lp_cntr_updn_df #(parameter width = 8, parameter rst_mode = 0,
                          parameter reg_trmcnt = 0) (
  input              clk,
  input              rst_n,
  input              enable,
  input              up_dn,
  input              ld_n,
  input  [width-1:0] ld_count,
  input  [width-1:0] term_val,
  output [width-1:0] count,
  output             term_count_n
);
  reg  [width-1:0] count_q;
  reg              tc_q;
  wire [width-1:0] nxt = up_dn ? count_q + 1'b1 : count_q - 1'b1;
  wire [width-1:0] count_d = !ld_n ? ld_count : (enable ? nxt : count_q);
  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin count_q <= {width{1'b0}}; tc_q <= 1'b1; end
        else begin count_q <= count_d; tc_q <= (count_d != term_val); end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin count_q <= {width{1'b0}}; tc_q <= 1'b1; end
        else begin count_q <= count_d; tc_q <= (count_d != term_val); end
    end
  endgenerate
  assign count        = count_q;
  assign term_count_n = (reg_trmcnt != 0) ? tc_q : (count_q != term_val);
endmodule
