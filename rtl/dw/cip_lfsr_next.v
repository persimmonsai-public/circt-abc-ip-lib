// cip_lfsr_next -- one step of this library's LFSR, forwards and backwards
// (internal helper of the DW03_lfsr_* counters; no vendor name).
//   Fibonacci form, XNOR feedback (the convention of Xilinx XAPP052):
//     up = {q[width-2:0], fb},  fb = XNOR of the tapped bits q[t-1]
//     dn = the state whose 'up' is q
//   With XNOR feedback the all-zeros state (the reset value) is on the
//   maximal-length cycle of 2**width - 1 states; all ones is the lock-up
//   state (it maps to itself). width = 1 toggles.
//   The taps (bit t-1 set for tap t) are primitive polynomials found by
//   this library's own search (fewest taps, then the highest taps); every
//   one was checked primitive (order of x = 2**width - 1). Library-defined:
//   the vendor's polynomials and shift direction are not public.
module cip_lfsr_next #(parameter width = 8) (
  input  [width-1:0] q,
  output [width-1:0] up,
  output [width-1:0] dn
);
  localparam [49:0] TAPS =
    (width ==  1) ? 50'h0000000000001 :
    (width ==  2) ? 50'h0000000000003 :
    (width ==  3) ? 50'h0000000000006 :
    (width ==  4) ? 50'h000000000000c :
    (width ==  5) ? 50'h0000000000014 :
    (width ==  6) ? 50'h0000000000030 :
    (width ==  7) ? 50'h0000000000060 :
    (width ==  8) ? 50'h00000000000e1 :
    (width ==  9) ? 50'h0000000000110 :
    (width == 10) ? 50'h0000000000240 :
    (width == 11) ? 50'h0000000000500 :
    (width == 12) ? 50'h0000000000e08 :
    (width == 13) ? 50'h0000000001c80 :
    (width == 14) ? 50'h0000000003802 :
    (width == 15) ? 50'h0000000006000 :
    (width == 16) ? 50'h000000000d008 :
    (width == 17) ? 50'h0000000012000 :
    (width == 18) ? 50'h0000000020400 :
    (width == 19) ? 50'h0000000072000 :
    (width == 20) ? 50'h0000000090000 :
    (width == 21) ? 50'h0000000140000 :
    (width == 22) ? 50'h0000000300000 :
    (width == 23) ? 50'h0000000420000 :
    (width == 24) ? 50'h0000000e10000 :
    (width == 25) ? 50'h0000001200000 :
    (width == 26) ? 50'h0000003880000 :
    (width == 27) ? 50'h0000007200000 :
    (width == 28) ? 50'h0000009000000 :
    (width == 29) ? 50'h0000014000000 :
    (width == 30) ? 50'h0000038000040 :
    (width == 31) ? 50'h0000048000000 :
    (width == 32) ? 50'h00000e0000200 :
    (width == 33) ? 50'h0000100080000 :
    (width == 34) ? 50'h0000380000040 :
    (width == 35) ? 50'h0000500000000 :
    (width == 36) ? 50'h0000801000000 :
    (width == 37) ? 50'h0001c08000000 :
    (width == 38) ? 50'h0003401000000 :
    (width == 39) ? 50'h0004400000000 :
    (width == 40) ? 50'h000e000000010 :
    (width == 41) ? 50'h0012000000000 :
    (width == 42) ? 50'h0038000001000 :
    (width == 43) ? 50'h0070040000000 :
    (width == 44) ? 50'h00d0000000020 :
    (width == 45) ? 50'h01b0000000000 :
    (width == 46) ? 50'h0341000000000 :
    (width == 47) ? 50'h0420000000000 :
    (width == 48) ? 50'h0d00000080000 :
    (width == 49) ? 50'h1008000000000 :
    (width == 50) ? 50'h3800200000000 :
    50'h0;
  localparam [width-1:0] T = TAPS[width-1:0];
  wire fb = ~^(q & T);
  generate if (width == 1) begin : g_w1
    assign up = ~q;
    assign dn = ~q;
  end else begin : g_wn
    assign up = {q[width-2:0], fb};
    // the bit shifted out: the up step's XNOR solved for q_prev[width-1]
    wire top = ~q[0] ^ (^(q[width-1:1] & T[width-2:0]));
    assign dn = {top, q[width-1:1]};
  end endgenerate
endmodule
