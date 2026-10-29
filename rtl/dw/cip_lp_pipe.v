// cip_lp_pipe -- internal helper (carries no vendor name) behind
// DW_lp_pipe_mgr, DW_piped_mac and the DW_lp_piped_* blocks. Pipeline
// manager: valid tracking, bubble collapsing and per-stage register
// enables for a `stages`-register datapath pipeline.
//   Stage i holds data when v[i] = 1; stage stages-1 is the output.
//   The output is pushed (push_out_n = 0) when it holds data and
//   accept_n = 0. A stage can load when it is empty or its data leaves at
//   this edge; stage 0 loads a launch, stage i the data of stage i - 1.
//   pipe_en_bus[i] = 1 exactly when stage i loads, so empty stages are not
//   clocked and data moves on into bubbles while the output stalls.
//   pipe_full = launch could not be taken now (every stage holds data and
//     the output is not pushed); pipe_ovf = launch while pipe_full (that
//     launch is dropped). Both combinational.
//   arrive = the output stage holds data, arrive_id = its launch_id.
//   pipe_census = number of stages holding data.
//   rst_n: asynchronous (rst_mode = 0) or synchronous (1); init_n:
//   synchronous. Both active low, both empty the pipeline (the ids are
//   cleared by rst_n only).
module cip_lp_pipe #(parameter stages = 2, parameter id_width = 2, parameter rst_mode = 0) (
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
  localparam integer CW = $clog2(stages + 1);

  reg  [stages-1:0]          v;
  reg  [stages*id_width-1:0] id;                 // id[id_width-1:0] = stage 0
  wire [stages:0]            src_v  = {v, launch};
  wire [(stages+1)*id_width-1:0] src_id = {id, launch_id};

  // can[i]: stage i may load at this edge; leave[i]: its data moves on.
  wire [stages:0]   can;
  wire [stages-1:0] leave;
  wire              push = v[stages-1] & ~accept_n;
  assign can[stages] = 1'b0;                     // unused
  genvar i;
  generate
    for (i = 0; i < stages; i = i + 1) begin : g_st
      if (i == stages - 1) begin : g_out
        assign leave[i] = push;
      end else begin : g_mid
        assign leave[i] = v[i] & can[i+1];
      end
      assign can[i]         = ~v[i] | leave[i];
      assign pipe_en_bus[i] = src_v[i] & can[i];
    end
  endgenerate

  wire [stages-1:0] v_d = pipe_en_bus | (v & ~leave);
  wire [stages*id_width-1:0] id_d;
  generate
    for (i = 0; i < stages; i = i + 1) begin : g_id
      assign id_d[i*id_width +: id_width] = pipe_en_bus[i] ? src_id[i*id_width +: id_width]
                                                           : id[i*id_width +: id_width];
    end
  endgenerate

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          v  <= {stages{1'b0}};
          id <= {(stages*id_width){1'b0}};
        end else begin
          v  <= init_n ? v_d : {stages{1'b0}};
          id <= id_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          v  <= {stages{1'b0}};
          id <= {(stages*id_width){1'b0}};
        end else begin
          v  <= init_n ? v_d : {stages{1'b0}};
          id <= id_d;
        end
    end
  endgenerate

  // population count of v
  reg [CW-1:0] cnt;
  integer k;
  always @* begin
    cnt = {CW{1'b0}};
    for (k = 0; k < stages; k = k + 1) cnt = cnt + v[k];
  end

  assign pipe_full   = ~can[0];
  assign pipe_ovf    = launch & ~can[0];
  assign arrive      = v[stages-1];
  assign arrive_id   = id[(stages-1)*id_width +: id_width];
  assign push_out_n  = ~push;
  assign pipe_census = cnt;
endmodule
