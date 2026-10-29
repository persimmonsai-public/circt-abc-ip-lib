// Formal harness: DW_lp_cntr_updn_df with its port-level properties.
module DW_lp_cntr_updn_df_fv #(parameter width = 8, parameter rst_mode = 0, parameter reg_trmcnt = 0) (
  input clk, rst_n, enable, up_dn, ld_n, input [width-1:0] ld_count, term_val);
  wire [width-1:0] count; wire term_count_n;
  DW_lp_cntr_updn_df #(width, rst_mode, reg_trmcnt) dut (.clk(clk), .rst_n(rst_n), .enable(enable), .up_dn(up_dn), 
    .ld_n(ld_n), .ld_count(ld_count), .term_val(term_val), .count(count), .term_count_n(term_count_n));
  DW_lp_cntr_updn_df_props #(width, rst_mode, reg_trmcnt) props (.clk(clk), .rst_n(rst_n), .enable(enable), .up_dn(up_dn), 
    .ld_n(ld_n), .ld_count(ld_count), .term_val(term_val), .count(count), .term_count_n(term_count_n));
endmodule
