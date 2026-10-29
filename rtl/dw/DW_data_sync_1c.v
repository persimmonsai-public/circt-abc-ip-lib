// DW_data_sync_1c -- filtered single-clock data-bus synchronizer.
//   data_s goes through a DW_sync (f_sync_type stages, tst_mode scan) to s.
//   A transition starts when s changes and ends once s has held its value
//   for filt_d clk_d edges in a row (filt_d = 0: at the edge where the
//   change is seen). At that edge, if s differs from data_d, data_d <= s,
//   data_avail_d = 1 for one cycle, and max_skew_d <= the number of clk_d
//   edges between the first and the last change of s in that transition
//   (0 when every bit moved together; saturates at 2^(filt_size+1) - 1).
//   A transition that ends on the old data_d value (a glitch) is dropped.
//   rst_d_n: asynchronous, init_d_n: synchronous; both active low, both
//   clear every register (data_d = 0). verif_en is accepted and ignored.
module DW_data_sync_1c #(parameter width = 8, parameter f_sync_type = 2,
                         parameter filt_size = 1, parameter tst_mode = 0,
                         parameter verif_en = 1) (
  input                  clk_d,
  input                  rst_d_n,
  input                  init_d_n,
  input  [width-1:0]     data_s,
  input  [filt_size-1:0] filt_d,
  input                  test,
  output                 data_avail_d,
  output [width-1:0]     data_d,
  output [filt_size:0]   max_skew_d
);
  localparam integer SW = filt_size + 1;
  localparam [SW-1:0] SMAX = {SW{1'b1}};
  localparam [filt_size:0] FMAX = {(filt_size+1){1'b1}};

  wire [width-1:0] s;
  DW_sync #(width, f_sync_type, tst_mode, verif_en) u_sync (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(data_s),
    .test(test), .data_d(s));

  reg [width-1:0]   prev, dq;
  reg [filt_size:0] stable;      // edges since the last change (saturating)
  reg               busy;        // inside a transition
  reg [SW-1:0]      since, last; // edges since its first change / at its last change
  reg [SW-1:0]      skew_q;
  reg               av_q;

  wire              chg   = (s != prev);
  wire [filt_size:0] st   = chg ? {(filt_size+1){1'b0}}
                          : ((stable == FMAX) ? stable : stable + 1'b1);
  wire              open_ = busy | chg;
  wire              done  = open_ & (st >= {1'b0, filt_d});
  wire [SW-1:0]     sin   = !busy ? {SW{1'b0}} : ((since == SMAX) ? since : since + 1'b1);
  wire [SW-1:0]     lst   = chg ? sin : last;
  wire              take  = done & (s != dq);

  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n) begin
      prev <= {width{1'b0}}; dq <= {width{1'b0}}; stable <= {(filt_size+1){1'b0}};
      busy <= 1'b0; since <= {SW{1'b0}}; last <= {SW{1'b0}}; skew_q <= {SW{1'b0}}; av_q <= 1'b0;
    end else if (!init_d_n) begin
      prev <= {width{1'b0}}; dq <= {width{1'b0}}; stable <= {(filt_size+1){1'b0}};
      busy <= 1'b0; since <= {SW{1'b0}}; last <= {SW{1'b0}}; skew_q <= {SW{1'b0}}; av_q <= 1'b0;
    end else begin
      prev   <= s;
      stable <= st;
      busy   <= open_ & ~done;
      since  <= sin;
      last   <= lst;
      av_q   <= take;
      if (take) begin dq <= s; skew_q <= lst; end
    end

  assign data_avail_d = av_q;
  assign data_d       = dq;
  assign max_skew_d   = skew_q;
endmodule
