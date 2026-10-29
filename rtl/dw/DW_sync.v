// DW_sync -- multi-bit synchronizer: data_s (from another clock domain)
// through a chain of flops clocked by clk_d.
//   f_sync_type: 0 no synchronizer (data_d = data_s, single-clock use)
//                1 two stages, the first on the falling edge of clk_d
//                2, 3, 4 that many stages, all on the rising edge.
//   tst_mode 1: a falling-edge scan register captures data_s; while test = 1
//     it, not data_s, feeds the synchronizer. tst_mode 0: test is ignored.
//   rst_d_n clears every flop asynchronously, init_d_n synchronously (each
//   flop on its own clock edge).
//   verif_en is accepted and ignored: simulation is zero-delay, so no
//   metastability (random extra delay) is modelled.
module DW_sync #(parameter width = 8, parameter f_sync_type = 2,
                 parameter tst_mode = 0, parameter verif_en = 1) (
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  input  [width-1:0] data_s,
  input              test,
  output [width-1:0] data_d
);
  localparam integer FT = f_sync_type % 8;
  // rising-edge stages after the optional falling-edge first stage
  localparam integer NP = (FT == 0) ? 0 : (FT == 1) ? 1 : (FT > 4) ? 4 : FT;

  wire [width-1:0] din;
  wire [width-1:0] first;            // input of the rising-edge chain

  generate
    if (tst_mode == 1) begin : g_scan
      reg [width-1:0] scan_q;
      always @(negedge clk_d or negedge rst_d_n)
        if (!rst_d_n)      scan_q <= {width{1'b0}};
        else if (!init_d_n) scan_q <= {width{1'b0}};
        else               scan_q <= data_s;
      assign din = test ? scan_q : data_s;
    end else begin : g_noscan
      assign din = data_s;
    end

    if (FT == 1) begin : g_neg
      reg [width-1:0] neg_q;
      always @(negedge clk_d or negedge rst_d_n)
        if (!rst_d_n)      neg_q <= {width{1'b0}};
        else if (!init_d_n) neg_q <= {width{1'b0}};
        else               neg_q <= din;
      assign first = neg_q;
    end else begin : g_pos
      assign first = din;
    end

    if (NP == 0) begin : g_none
      assign data_d = first;
    end else begin : g_chain
      reg  [NP*width-1:0]     chain;
      wire [(NP+1)*width-1:0] shifted = {chain, first};
      always @(posedge clk_d or negedge rst_d_n)
        if (!rst_d_n)      chain <= {(NP*width){1'b0}};
        else if (!init_d_n) chain <= {(NP*width){1'b0}};
        else               chain <= shifted[NP*width-1:0];
      assign data_d = chain[NP*width-1 -: width];
    end
  endgenerate
endmodule
