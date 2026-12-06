// cip_lp_piped -- internal helper (carries no vendor name): the managed
// pipeline of the DW_lp_piped_* blocks. d (the combinational result of
// the launched operands) goes through R = in_reg + (stages - 1) + out_reg
// DW_pl_reg registers enabled by a cip_lp_pipe with R stages; q is the
// output stage. pipe_census is ceil(log2(max(1, R) + 1)) bits.
//   R = 0: no registers. The launch is the output: arrive = launch,
//   arrive_id = launch_id, push_out_n = ~(launch & ~accept_n); a launch
//   that is not accepted is lost, so pipe_full = accept_n, pipe_ovf =
//   launch & accept_n, pipe_census = 0.
//   rst_mode = 0: asynchronous, 1: synchronous rst_n (active low).
//   no_pm = 1: no flow control; accept_n is read as 0, so every result is
//   pushed as it arrives and the pipeline never stalls.
// circt-abc does not retime by default, so all R registers sit after the logic.
module cip_lp_piped #(parameter width = 8, parameter id_width = 8,
                      parameter in_reg = 0, parameter stages = 2,
                      parameter out_reg = 0, parameter rst_mode = 0,
                      parameter no_pm = 0) (
  input                         clk,
  input                         rst_n,
  input  [width-1:0]            d,
  output [width-1:0]            q,
  input                         launch,
  input  [id_width-1:0]         launch_id,
  output                        pipe_full,
  output                        pipe_ovf,
  input                         accept_n,
  output                        arrive,
  output [id_width-1:0]         arrive_id,
  output                        push_out_n,
  output [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0]
                                pipe_census
);
  localparam integer R  = in_reg + (stages - 1) + out_reg;
  wire acc_n = accept_n & (no_pm == 0);
  localparam integer CW = $clog2(((R > 1) ? R : 1) + 1);
  generate
    if (R == 0) begin : g_comb
      assign q           = d;
      assign arrive      = launch;
      assign arrive_id   = launch_id;
      assign push_out_n  = ~(launch & ~acc_n);
      assign pipe_full   = acc_n;
      assign pipe_ovf    = launch & acc_n;
      assign pipe_census = {CW{1'b0}};
    end else begin : g_pipe
      wire [R-1:0] en;
      cip_lp_pipe #(R, id_width, rst_mode) u_pm (
        .clk(clk), .rst_n(rst_n), .init_n(1'b1), .launch(launch), .launch_id(launch_id),
        .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(en),
        .accept_n(acc_n), .arrive(arrive), .arrive_id(arrive_id),
        .push_out_n(push_out_n), .pipe_census(pipe_census));
      DW_pl_reg #(width, 0, R + 1, 0, rst_mode) u_regs (
        .clk(clk), .rst_n(rst_n), .enable(en), .data_in(d), .data_out(q));
    end
  endgenerate
endmodule
