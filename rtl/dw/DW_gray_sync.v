// DW_gray_sync -- Gray-coded counter synchronizer: a binary counter in clk_s,
// its value carried to clk_d as a Gray code.
//   Source counter: count_s advances by one on clk_s when en_s = 1 and wraps
//     from 2^width - 2*offset - 1 to 0 (so with offset > 0 it counts over
//     2^width - 2*offset values).
//     offset_count_s = count_s + offset.
//     reg_count_s / reg_offset_count_s 1: the outputs show the registered
//     count; 0: the count after this cycle's en_s (combinational).
//   Crossing: the flop gray(count + offset) ^ gray(offset) (the window
//     [offset, 2^width - offset) of the reflected Gray code is cyclic, so
//     every step, the wrap included, changes one bit; the XOR makes the reset
//     value 0), then pipe_delay (0..2) further clk_s flops, then DW_sync
//     (f_sync_type, tst_mode, test) into clk_d.
//   count_d = the synchronized code converted back to a count (same scale
//     as count_s); reg_count_d 1: through one more clk_d flop, 0: direct.
//   rst_*_n asynchronous, init_*_n synchronous resets of each domain.
//   verif_en is ignored.
module DW_gray_sync #(parameter width = 8, parameter offset = 0,
                      parameter reg_count_d = 1, parameter f_sync_type = 2,
                      parameter tst_mode = 0, parameter verif_en = 2,
                      parameter pipe_delay = 0, parameter reg_count_s = 1,
                      parameter reg_offset_count_s = 1) (
  input              clk_s,
  input              rst_s_n,
  input              init_s_n,
  input              en_s,
  output [width-1:0] count_s,
  output [width-1:0] offset_count_s,
  input              clk_d,
  input              rst_d_n,
  input              init_d_n,
  output [width-1:0] count_d,
  input              test
);
  localparam [width-1:0] OFS  = offset;
  localparam [width-1:0] GOFF = OFS ^ (OFS >> 1);
  localparam [width-1:0] LASTC = {width{1'b1}} - 2 * OFS;
  localparam integer     NPD  = (pipe_delay > 2) ? 2 : pipe_delay;

  // ---- source domain ----
  reg  [width-1:0] cnt, code;
  wire [width-1:0] cnt_d  = ~en_s ? cnt : (cnt == LASTC) ? {width{1'b0}} : cnt + 1'b1;
  wire [width-1:0] cnt_do = cnt_d + OFS;
  wire [width-1:0] code_d = (cnt_do ^ (cnt_do >> 1)) ^ GOFF;
  wire [width-1:0] code_x;                         // after the pipeline
  generate
    if (NPD == 0) begin : g_nopipe
      always @(posedge clk_s or negedge rst_s_n)
        if (!rst_s_n)       begin cnt <= {width{1'b0}}; code <= {width{1'b0}}; end
        else if (!init_s_n) begin cnt <= {width{1'b0}}; code <= {width{1'b0}}; end
        else                begin cnt <= cnt_d;         code <= code_d;        end
      assign code_x = code;
    end else begin : g_pipe
      reg  [NPD*width-1:0]     pipe;
      wire [(NPD+1)*width-1:0] shifted = {pipe, code};
      always @(posedge clk_s or negedge rst_s_n)
        if (!rst_s_n)       begin cnt <= {width{1'b0}}; code <= {width{1'b0}}; pipe <= {(NPD*width){1'b0}}; end
        else if (!init_s_n) begin cnt <= {width{1'b0}}; code <= {width{1'b0}}; pipe <= {(NPD*width){1'b0}}; end
        else                begin cnt <= cnt_d;         code <= code_d;        pipe <= shifted[NPD*width-1:0]; end
      assign code_x = pipe[NPD*width-1 -: width];
    end
  endgenerate
  assign count_s        = reg_count_s ? cnt : cnt_d;
  assign offset_count_s = reg_offset_count_s ? cnt + OFS : cnt_do;

  // ---- destination domain ----
  wire [width-1:0] code_d_s;
  DW_sync #(.width(width), .f_sync_type(f_sync_type), .tst_mode(tst_mode), .verif_en(0)) u_sync (
    .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(init_d_n), .data_s(code_x),
    .test(test), .data_d(code_d_s));
  wire [width-1:0] g = code_d_s ^ GOFF;
  wire [width-1:0] e;
  genvar b;
  generate
    for (b = 0; b < width; b = b + 1) begin : g_g2b
      assign e[b] = ^(g >> b);
    end
  endgenerate
  wire [width-1:0] c = e - OFS;
  reg  [width-1:0] cd_q;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n)       cd_q <= {width{1'b0}};
    else if (!init_d_n) cd_q <= {width{1'b0}};
    else                cd_q <= c;
  assign count_d = reg_count_d ? cd_q : c;
endmodule
