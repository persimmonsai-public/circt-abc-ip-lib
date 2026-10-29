// Port-level properties of DW_arb_rr (flow/formal.py), from the
// contract in rtl/dw/DW_arb_rr.v's header and doc/families/code.md:
//   C1 effective requests req = enable ? request & ~mask : 0
//   C2 the first effective request after the last granted index L
//      (wrapping) wins; L starts at n-1 and moves to every new grant
//   C3 granted = some requester granted; grant one-hot (or 0)
//   C4 grant_index per index_mode: 0/1 position+1 (0 for none; mode 0
//      wraps n to 0), 2 position (0 for none), 3 position (all ones for none)
//   C5 output_mode 1: outputs show the decision of the last clock edge;
//      0: the current decision
//   C6 rst_n / init_n: L back to n-1, registered outputs to "nothing granted"
//   F  fairness (follows from C2, checked separately as a bounded wait):
//      a requester whose effective request stays up is granted within n
//      decisions
module DW_arb_rr_props #(parameter n = 4, parameter output_mode = 1, parameter index_mode = 0) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, mask,
  input granted, input [n-1:0] grant,
  input [$clog2(n + (index_mode % 2))-1:0] grant_index
);
  localparam integer IW = $clog2(n + (index_mode % 2));
  localparam integer LW = $clog2(n) + 1;
  reg          init = 1'b1;
  reg [LW-1:0] L = n - 1;                      // ghost last-granted index
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};   // C1

  // C2: the decision, as a scan from L+1 around the ring
  reg [n-1:0]  dg;
  reg [LW-1:0] di;
  reg          found;
  integer k, j;
  always @* begin
    dg = 0; di = 0; found = 0;
    for (k = 1; k <= n; k = k + 1) begin
      j = (L + k) % n;
      if (!found && req[j]) begin found = 1; dg = 1 << j; di = j; end
    end
  end
  // C4: index encoding of a decision
  function [IW-1:0] enc(input f, input [LW-1:0] i);
    case (index_mode)
      0, 1:    enc = f ? i + 1 : 0;
      2:       enc = f ? i : 0;
      default: enc = f ? i : {IW{1'b1}};
    endcase
  endfunction

  // the decision the outputs must show (C5)
  reg          pf = 1'b0;                      // previous edge's decision
  reg [n-1:0]  pg = 0;
  reg [LW-1:0] pi = 0;
  wire         ef = output_mode ? pf : found;
  wire [n-1:0] eg = output_mode ? pg : dg;
  wire [LW-1:0] ei = output_mode ? pi : di;

  // F: per-requester wait counters
  reg [LW:0] wait_c [0:n-1];
  integer w;
  initial for (w = 0; w < n; w = w + 1) wait_c[w] = 0;

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n || !init_n) begin
      L <= n - 1; pf <= 1'b0; pg <= 0; pi <= 0;            // C6
      for (w = 0; w < n; w = w + 1) wait_c[w] <= 0;
    end else begin
      if (found) L <= di;
      pf <= found; pg <= dg; pi <= di;
      for (w = 0; w < n; w = w + 1)
        wait_c[w] <= (req[w] && !dg[w]) ? wait_c[w] + 1'b1 : 0;
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);
    if (!init && rst_n) begin
      assert(granted == ef);                               // C3, C5
      assert(grant == eg);                                 // C2, C5
      assert(grant_index == enc(ef, ei));                  // C4
      assert((grant & (grant - 1'b1)) == 0);               // one-hot or 0
      assert(granted == |grant);
      for (w = 0; w < n; w = w + 1) assert(wait_c[w] < n);  // F
    end
    cover(rst_n && init_n && granted && grant[n-1] && $past(granted) && $past(grant[0]));
    cover(rst_n && init_n && wait_c[0] == n - 1);
  end
endmodule
