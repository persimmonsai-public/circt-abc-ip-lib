// DW_8b10b_unbal -- predicts whether a character's 8b/10b code-group is
// unbalanced, i.e. flips the running disparity (IEEE 802.3 clause 36 code,
// cip_8b10b_enc1.v). The answer does not depend on the current disparity.
//   unbal = 1: the code-group has disparity +-2 (it flips RD); 0: balanced.
//   k_char = 1 with data_in not a special character: predicted as the data
//   character (as the encoder sends it). k28_5_only = 1: k_char = 1 means
//   K28.5 (unbal = 1) whatever data_in is.
// Interface: Synopsys's public DW_8b10b_unbal_inst.v / _inst.vhd.
module DW_8b10b_unbal #(parameter k28_5_only = 0) (
  input       k_char,
  input [7:0] data_in,
  output      unbal
);
  wire [9:0] cg;
  cip_8b10b_enc1 #(.k28_5_only(k28_5_only)) u_enc (
    .rd_in(1'b0), .k(k_char), .din(data_in), .cg(cg), .rd_out(unbal));
endmodule
