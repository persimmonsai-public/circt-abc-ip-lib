// cip_qsync -- internal helper (carries no vendor name) behind
// DW_data_qsync_hl and DW_data_qsync_lh: a data transfer between two
// related (quasi-synchronous) clocks, so without synchronizer flops.
//   clk_s: send_s = 1 at an edge flips a toggle and, with reg_s = 1,
//   captures data_s into a holding register (reg_s = 0: data_s itself is
//   transferred and must stay stable until it has been taken).
//   clk_d: each toggle change seen at an edge pulses data_avail_d (one
//   cycle, from a flop); with reg_d = 1, data_d is loaded at that edge
//   from the holding register (reg_d = 0: data_d is the holding register /
//   data_s itself).
//   Sends must be at least one clk_d period apart; two sends within one
//   clk_d period flip the toggle back and are both lost.
//   rst_*_n asynchronous, init_*_n synchronous, per domain, active low.
module cip_qsync #(parameter width = 8, parameter reg_s = 1, parameter reg_d = 1) (
  input              clk_s,
  input              rst_s_n,
  input              init_s_n,
  input              send_s,
  input  [width-1:0] data_s,
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  output             data_avail_d,
  output [width-1:0] data_d
);
  reg             tog;
  reg [width-1:0] hold;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n)       begin tog <= 1'b0; hold <= {width{1'b0}}; end
    else if (!init_s_n) begin tog <= 1'b0; hold <= {width{1'b0}}; end
    else if (send_s)    begin tog <= ~tog; hold <= data_s; end
  wire [width-1:0] src = (reg_s != 0) ? hold : data_s;

  reg             seen, av;
  reg [width-1:0] dq;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       begin seen <= 1'b0; av <= 1'b0; dq <= {width{1'b0}}; end
    else if (!init_d_n) begin seen <= 1'b0; av <= 1'b0; dq <= {width{1'b0}}; end
    else begin
      seen <= tog;
      av   <= (tog != seen);
      if (tog != seen) dq <= src;
    end
  assign data_avail_d = av;
  assign data_d       = (reg_d != 0) ? dq : src;
endmodule
