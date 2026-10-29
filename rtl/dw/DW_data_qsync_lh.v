// DW_data_qsync_lh -- quasi-synchronous data-bus transfer, destination clock
// faster than (clk_ratio times) the source clock.
// Behaviour: cip_qsync.v (toggle transfer, no synchronizer flops).
//   reg_data_s = 0: data_s is not registered (hold it until taken);
//   reg_data_d = 0: data_d is not a destination register.
//   clk_ratio, tst_mode and test are accepted and ignored: the clocks are
//   related, so the transfer needs no synchronizer to scan or to size.
module DW_data_qsync_lh #(parameter width = 8, parameter clk_ratio = 2,
                          parameter reg_data_s = 1, parameter reg_data_d = 1,
                          parameter tst_mode = 0) (
  input              clk_s,
  input              rst_s_n,
  input              init_s_n,
  input              send_s,
  input  [width-1:0] data_s,
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  output             data_avail_d,
  output [width-1:0] data_d,
  input              test
);
  cip_qsync #(width, reg_data_s, reg_data_d) u_q (
    .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(init_s_n), .send_s(send_s), .data_s(data_s),
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_avail_d(data_avail_d),
    .data_d(data_d));
endmodule
