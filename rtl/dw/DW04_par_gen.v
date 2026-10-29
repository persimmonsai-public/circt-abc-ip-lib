// DW04_par_gen -- parity generator / checker.
//   par_type = 0: even parity, parity = ^datain (data plus parity bit hold
//                 an even number of ones)
//   par_type = 1: odd parity,  parity = ~^datain
// The par_type encoding is library-defined. Interface: Synopsys's public
// DW04_par_gen_inst.v.
module DW04_par_gen #(parameter width = 8, parameter par_type = 1) (
  input  [width-1:0] datain,
  output             parity
);
  assign parity = (^datain) ^ (par_type != 0);
endmodule
