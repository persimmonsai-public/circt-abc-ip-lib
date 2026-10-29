// DW_lp_pipe_mgr -- pipeline manager: valid tracking, bubble collapsing and
// per-stage register enables for a `stages`-register datapath pipeline
// (the public template drives DW_pl_reg's enable with pipe_en_bus).
// Behaviour: see cip_lp_pipe.v (here with an asynchronous rst_n).
module DW_lp_pipe_mgr #(parameter stages = 2, parameter id_width = 2) (
  input                          clk,
  input                          rst_n,
  input                          init_n,
  input                          launch,
  input  [id_width-1:0]          launch_id,
  output                         pipe_full,
  output                         pipe_ovf,
  output [stages-1:0]            pipe_en_bus,
  input                          accept_n,
  output                         arrive,
  output [id_width-1:0]          arrive_id,
  output                         push_out_n,
  output [$clog2(stages+1)-1:0]  pipe_census
);
  cip_lp_pipe #(stages, id_width, 0) u_pipe (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .launch(launch), .launch_id(launch_id),
    .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(pipe_en_bus),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(pipe_census));
endmodule
