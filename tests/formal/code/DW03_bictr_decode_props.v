// Port-level properties of DW03_bictr_decode (flow/formal.py), from the
// contract in rtl/dw/DW03_bictr_decode.v's header, doc/families/code.md
// ("Binary counters") and doc/ip/DW03_bictr_decode.md, not from the
// implementation. The count itself is not a port: a ghost count (defined
// by the contract) is rebuilt from the controls.
//   C1 reset asynchronous, active low -> count = 0 (at once, and after it)
//   C2 load synchronous, active low -> count = data, priority over cen
//   C3 cen = 1: up_dn = 1 counts up, 0 down, wrapping mod 2^width;
//      cen = 0 (and no load): count holds
//   C4 count_dec = 1 << count (one-hot)
//   C5 tercnt = all ones counting up, zero counting down
module DW03_bictr_decode_props #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset,
  input [(1<<width)-1:0] count_dec, input tercnt
);
  localparam integer N = 1 << width;
  reg init = 1'b1;
  reg [width-1:0] g = 0;                                       // ghost count
  always @(posedge clk) begin
    init <= 1'b0;
    if (!reset)     g <= 0;                                    // C1
    else if (!load) g <= data;                                 // C2
    else if (cen)   g <= up_dn ? g + 1'b1 : g - 1'b1;          // C3
  end
  wire [width-1:0] gc = reset ? g : {width{1'b0}};             // C1: asynchronous
  wire [N-1:0] one = 1;

  always @(posedge clk) begin
    if (init) assume(!reset);                                  // start from reset
    assert(count_dec == (one << gc));                          // C4 (C1-C3 through it)
    assert(tercnt == (up_dn ? (gc == {width{1'b1}}) : (gc == 0))); // C5
    // reachability
    cover(reset && $past(reset) && $past(load) && $past(cen) && $past(up_dn)
          && $past(count_dec[N-1]) && count_dec[0]);           // wrap up
    cover(reset && $past(reset) && $past(load) && $past(cen) && !$past(up_dn)
          && $past(count_dec[0]) && count_dec[N-1]);           // wrap down
    cover(reset && $past(reset) && !$past(load) && $past(data) == N - 2 && count_dec[N-2]);
    cover(reset && tercnt && up_dn);
    cover(reset && tercnt && !up_dn && $past(count_dec[1]));
  end
endmodule
