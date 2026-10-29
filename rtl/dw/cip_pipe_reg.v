// cip_pipe_reg -- internal helper (carries no vendor name): a chain of
// `depth` registers used by the _pipe and _stage blocks. depth = 0 is a
// wire.
//   stall_mode = 0: every register loads every cycle (en is ignored);
//                1: all registers load when en = 1 and hold when en = 0.
//   rst_mode   = 0: no reset; 1: asynchronous, active low;
//                2: synchronous, active low. Reset clears to 0.
// The chain sits after the block's combinational logic: circt-abc does not
// retime, so the registers do not split the logic into balanced stages.
module cip_pipe_reg #(parameter width = 8, parameter depth = 1,
                      parameter stall_mode = 1, parameter rst_mode = 1) (
  input              clk,
  input              rst_n,
  input              en,
  input  [width-1:0] d,
  output [width-1:0] q
);
  generate
    if (depth == 0) begin : g_wire
      assign q = d;
    end else begin : g_reg
      reg  [depth*width-1:0]     r;      // r[width-1:0] is the newest stage
      wire [(depth+1)*width-1:0] cat = {r, d};
      wire [depth*width-1:0]     nx  = cat[depth*width-1:0];
      wire ld = (stall_mode == 0) | en;
      if (rst_mode == 1) begin : g_async
        always @(posedge clk or negedge rst_n)
          if (!rst_n)  r <= {(depth*width){1'b0}};
          else if (ld) r <= nx;
      end else if (rst_mode == 2) begin : g_sync
        always @(posedge clk)
          if (!rst_n)  r <= {(depth*width){1'b0}};
          else if (ld) r <= nx;
      end else begin : g_none
        always @(posedge clk)
          if (ld) r <= nx;
      end
      assign q = r[depth*width-1 -: width];
    end
  endgenerate
endmodule
