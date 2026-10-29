// DW_shifter -- combined arithmetic and barrel shifter.
//   sh is unsigned (sh_tc = 0) or two's complement (sh_tc = 1); sh >= 0
//   moves data left by sh, sh < 0 moves it right by -sh.
//   sh_mode = 1: arithmetic shift. Vacated positions take the padding bit,
//     except that a right shift with data_tc = 1 fills with the (possibly
//     inverted) data's sign bit. Shifts of data_width or more leave only
//     fill.
//   sh_mode = 0: barrel shift (rotate), the amount taken mod data_width.
//   inv_mode (library-defined): bit 0 = padding bit value (0 or 1), bit 1 =
//     data_in is inverted before shifting. data_out is never inverted.
module DW_shifter #(parameter data_width = 8, parameter sh_width = 3,
                    parameter inv_mode = 0) (
  input  [data_width-1:0] data_in,
  input                   data_tc,
  input  [sh_width-1:0]   sh,
  input                   sh_tc,
  input                   sh_mode,
  output [data_width-1:0] data_out
);
  localparam integer W = data_width;
  localparam [0:0] PAD = inv_mode % 2;
  localparam [0:0] INV = (inv_mode / 2) % 2;
  wire [W-1:0] din = INV ? ~data_in : data_in;
  wire              neg = sh_tc & sh[sh_width-1];
  wire [sh_width:0] mag = neg ? ({1'b0, ~sh} + 1'b1) : {1'b0, sh};

  // Right moves are left moves of the bit-reversed word.
  wire [W-1:0] din_r, core_r;
  wire [W-1:0] core;
  genvar i, k;
  generate
    for (i = 0; i < W; i = i + 1) begin : g_rev
      assign din_r[i]  = din[W-1-i];
      assign core_r[i] = core[W-1-i];
    end
  endgenerate
  wire [W-1:0] src  = neg ? din_r : din;
  wire         fill = (neg & data_tc) ? din[W-1] : PAD;
  wire [W-1:0] ones = {W{1'b1}};
  wire [W-1:0] shl  = (src << mag) | ({W{fill}} & ~(ones << mag));
  // log-depth rotator: stage k rotates left by 2^k mod W when mag[k]
  wire [W-1:0] st [0:sh_width+1];
  assign st[0] = src;
  generate
    for (k = 0; k <= sh_width; k = k + 1) begin : g_rot
      localparam integer R = (1 << k) % W;
      wire [2*W-1:0] dbl = {st[k], st[k]};
      assign st[k+1] = mag[k] ? dbl[2*W-1-R -: W] : st[k];
    end
  endgenerate
  assign core     = sh_mode ? shl : st[sh_width+1];
  assign data_out = neg ? core_r : core;
endmodule
