// Helper invariants for the DW_fir_seq proof (flow/formal.py: RTL-aware,
// used only to make the port-level properties of DW_fir_seq_props.v
// inductive; they add no requirement of their own). Ports dut__<sig> and
// props__<sig> are wired by flow/formal.py to that signal of the harness's
// `dut` (rtl/dw/DW_fir_seq.v) and `props` instances.
//   A1  the coefficient chain and the sample line equal the ghost copies
//   A2  the tap counter equals the ghost count of edges to go; start's flop
//       equals the ghost "run accepted"
//   A3  during a computation the accumulator holds init_acc_val plus the
//       taps added so far (k = 0 .. order-left-1), for a computation with no
//       coefficient shift or tc change (the only ones whose result is checked)
module DW_fir_seq_aux #(parameter data_in_width = 8, parameter coef_width = 8,
                        parameter data_out_width = 16, parameter order = 6) (
  input clk, rst_n,
  input [order*coef_width-1:0]    dut__c,
  input [order*data_in_width-1:0] dut__xd,
  input [data_out_width-1:0]      dut__acc,
  input [$clog2(order + 1)-1:0]   dut__tap,
  input                           dut__start_q,
  input                           props__init,
  input [order*coef_width-1:0]    props__c,
  input [order*data_in_width-1:0] props__x,
  input [data_out_width-1:0]      props__acc0,
  input [7:0]                     props__left,
  input                           props__st,
  input                           props__tcs,
  input                           props__clean
);
  localparam integer DW = data_in_width, CW = coef_width, OW = data_out_width;
  localparam integer PW = DW + CW;
  localparam integer TW = $clog2(order + 1);
  integer k;

  function [OW-1:0] term(input [DW-1:0] xv, input [CW-1:0] cv, input t);
    reg [PW-1:0] xe, ce, pr;
    reg [OW+PW-1:0] pe;
    begin
      xe = t ? {{CW{xv[DW-1]}}, xv} : {{CW{1'b0}}, xv};
      ce = t ? {{DW{cv[CW-1]}}, cv} : {{DW{1'b0}}, cv};
      pr = xe * ce;
      pe = t ? {{OW{pr[PW-1]}}, pr} : {{OW{1'b0}}, pr};
      term = pe[OW-1:0];
    end
  endfunction

  reg [OW-1:0] part;
  always @* begin
    part = props__acc0;
    for (k = 0; k < order; k = k + 1)
      if (k < order - props__left) part = part + term(props__x[k*DW +: DW], props__c[k*CW +: CW], props__tcs);
  end

  always @(posedge clk) if (rst_n && !props__init) begin
    assert(dut__c == props__c && dut__xd == props__x);                 // A1
    assert(dut__tap == props__left[TW-1:0] && props__left <= order && dut__start_q == props__st);  // A2
    if (props__left == order) assert(dut__acc == props__acc0);         // A3
    else if (props__left != 0 && props__clean) assert(dut__acc == part);
  end
endmodule
