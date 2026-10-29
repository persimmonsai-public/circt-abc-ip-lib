// Formal harness: DW_lp_fifo_1c_df with its port-level properties.
module DW_lp_fifo_1c_df_fv #(parameter width = 8, parameter depth = 8,
                             parameter mem_mode = 3, parameter arch_type = 1,
                             parameter af_from_top = 1, parameter ram_re_ext = 0,
                             parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, init_n, input [$clog2(depth+1)-1:0] ae_level, af_level,
  input level_change, push_n, input [width-1:0] data_in, input pop_n);
  wire [width-1:0] data_out;
  wire [$clog2(depth+1)-1:0] word_cnt;
  wire empty, almost_empty, half_full, almost_full, full, error;
  DW_lp_fifo_1c_df #(width, depth, mem_mode, arch_type, af_from_top, ram_re_ext,
                     err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .ae_level(ae_level), .af_level(af_level),
    .level_change(level_change), .push_n(push_n), .data_in(data_in), .pop_n(pop_n),
    .data_out(data_out), .word_cnt(word_cnt), .empty(empty), .almost_empty(almost_empty),
    .half_full(half_full), .almost_full(almost_full), .full(full), .error(error));
  DW_lp_fifo_1c_df_props #(width, depth, mem_mode, arch_type, af_from_top, ram_re_ext,
                           err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .ae_level(ae_level), .af_level(af_level),
    .level_change(level_change), .push_n(push_n), .data_in(data_in), .pop_n(pop_n),
    .data_out(data_out), .word_cnt(word_cnt), .empty(empty), .almost_empty(almost_empty),
    .half_full(half_full), .almost_full(almost_full), .full(full), .error(error));
endmodule
