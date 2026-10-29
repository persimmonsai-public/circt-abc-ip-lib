// Formal harness: DW_lp_pipe_mgr with its port-level properties.
module DW_lp_pipe_mgr_fv #(parameter stages = 2, parameter id_width = 2) (
  input clk, rst_n, init_n, launch, input [id_width-1:0] launch_id, input accept_n);
  wire pipe_full, pipe_ovf, arrive, push_out_n;
  wire [stages-1:0] pipe_en_bus;
  wire [id_width-1:0] arrive_id;
  wire [$clog2(stages+1)-1:0] pipe_census;
  DW_lp_pipe_mgr #(stages, id_width) dut (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .launch(launch), .launch_id(launch_id),
    .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(pipe_en_bus),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(pipe_census));
  DW_lp_pipe_mgr_props #(stages, id_width) props (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .launch(launch), .launch_id(launch_id),
    .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(pipe_en_bus),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(pipe_census));
endmodule
