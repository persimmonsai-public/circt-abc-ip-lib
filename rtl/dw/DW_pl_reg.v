// DW_pl_reg -- pipeline register with an individual enable per stage.
//   N = in_reg + (stages - 1) + out_reg registers in a chain; data_out is
//   data_in delayed by N enabled clock edges (N = 0: a wire).
//   enable[i] loads register i (register 0 takes data_in, register i takes
//   register i - 1); a register whose enable is low holds its value, so a
//   low enable stalls the data behind it and lets the data ahead move on.
//   rst_mode = 0: asynchronous, 1: synchronous reset; rst_n active low
//   clears every register to 0 whatever the enables.
// in_reg and out_reg only add one register each to the chain: since
// circt-abc does not retime by default, where the logic sits relative to the
// registers is the instantiating design's choice.
module DW_pl_reg #(parameter width = 8, parameter in_reg = 0, parameter stages = 4,
                   parameter out_reg = 0, parameter rst_mode = 0) (
  input                                 clk,
  input                                 rst_n,
  input  [stages-2+in_reg+out_reg:0]    enable,
  input  [width-1:0]                    data_in,
  output [width-1:0]                    data_out
);
  localparam integer N = stages - 1 + in_reg + out_reg;
  generate
    if (N == 0) begin : g_wire
      assign data_out = data_in;
    end else begin : g_reg
      reg  [N*width-1:0]     r;      // r[width-1:0] is register 0
      wire [(N+1)*width-1:0] cat = {r, data_in};
      wire [N*width-1:0]     nx;
      genvar i;
      for (i = 0; i < N; i = i + 1) begin : g_st
        assign nx[i*width +: width] = enable[i] ? cat[i*width +: width]
                                                : r[i*width +: width];
      end
      if (rst_mode == 0) begin : g_async
        always @(posedge clk or negedge rst_n)
          if (!rst_n) r <= {(N*width){1'b0}};
          else        r <= nx;
      end else begin : g_sync
        always @(posedge clk)
          if (!rst_n) r <= {(N*width){1'b0}};
          else        r <= nx;
      end
      assign data_out = r[N*width-1 -: width];
    end
  endgenerate
endmodule
