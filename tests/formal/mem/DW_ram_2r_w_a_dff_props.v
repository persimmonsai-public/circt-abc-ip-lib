// Port-level properties of DW_ram_2r_w_a_dff (flow/formal.py). Derived
// from the contract in rtl/dw/DW_ram_2r_w_a_dff.v's header, doc/families/mem.md
// (RAMs table) and doc/ip/DW_ram_2r_w_a_dff.md, not from the implementation:
// the only state here is a ghost copy of one word at an arbitrary address A
// plus the inputs of the previous step.
// Runs with `multiclock on` on the formal global clock ($global_clock); every
// input may change on every step. A register changes in the step of its
// clock edge, computed from the previous step's inputs, so the expected word
// (gnow) is computed combinationally from the previous step's inputs when
// this step is a write-clock edge.
//   K1 write clock: the rising edge of wr_n (test_mode = 0) or of test_clk
//      (test_mode = 1)
//   W1 normal mode: that edge writes data_in to mem[wr_addr] while cs_n is
//      low; cs_n, wr_addr and data_in must be stable around the edge
//      (assumed: equal on both sides of it)
//   W2 test mode: a write happens on the rising edge of test_clk while cs_n
//      and wr_n are both low (all stable around the edge, as for any clock)
//   W3 no other word changes, and an address >= depth is never written
//   R1 data_rd1_out = mem[rd1_addr], data_rd2_out = mem[rd2_addr]
//      (combinational, independent of cs_n)
//   R2 an address >= depth reads 0 (on either port)
//   Z  rst_n clears every word: rst_mode 0 asynchronously (reads give 0 while
//      rst_n is low), rst_mode 1 synchronously to the write clock (only on a
//      write-clock edge). rst_n is assumed not to change on a write-clock
//      edge.
// test_mode is held constant through a run (a scan setting; switching it would
// make an edge on the write clock, which the contract does not define); both
// values are explored in every configuration.
module DW_ram_2r_w_a_dff_props #(parameter data_width = 8, parameter depth = 8,
                                parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in, data_rd1_out, data_rd2_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  (* anyconst *) wire [AW-1:0] A;            // the tracked address
  reg                  init = 1'b1;
  reg                  pclk, pwr_n, pcs_n, prst_n, ptm;   // previous step's inputs
  reg [AW-1:0]         pwa;
  reg [data_width-1:0] pdin;
  reg [data_width-1:0] g = 0;                // ghost mem[A] up to the previous step
  reg                  known = (rst_mode == 0);   // g holds a defined value
  wire wclk  = test_mode ? test_clk : wr_n;                  // K1
  wire pwclk = test_mode ? pclk : pwr_n;
  wire wedge = !init && !pwclk && wclk;                      // a write-clock edge now
  wire wrA   = !pcs_n && (!test_mode || !pwr_n) && pwa == A; // W1, W2
  reg [data_width-1:0] gnow;                 // ghost mem[A] in this step
  reg                  knownnow;
  always @* begin
    gnow = g; knownnow = known;
    if (wedge) begin
      if (!prst_n)  begin gnow = 0;    knownnow = 1'b1; end  // Z (either mode)
      else if (wrA) begin gnow = pdin; knownnow = 1'b1; end  // W1, W2
    end
    if (rst_mode == 0 && !rst_n) begin gnow = 0; knownnow = 1'b1; end   // Z async
  end

  always @($global_clock) begin
    init <= 1'b0;
    pclk <= test_clk; pwr_n <= wr_n; pcs_n <= cs_n; prst_n <= rst_n; ptm <= test_mode;
    pwa <= wr_addr; pdin <= data_in;
    g <= gnow; known <= knownnow;
  end

  always @($global_clock) begin
    if (init) assume(!rst_n);                                // start from reset
    if (!init) assume(test_mode == ptm);
    if (wedge) begin                                         // stable around the edge
      assume(rst_n == prst_n && cs_n == pcs_n && wr_addr == pwa && data_in == pdin);
      if (test_mode) assume(wr_n == pwr_n);
    end
    if (rd1_addr >= depth) assert(data_rd1_out == 0);        // R2
    if (rd2_addr >= depth) assert(data_rd2_out == 0);
    if (rst_mode == 0 && !rst_n) begin                       // Z async
      assert(data_rd1_out == 0);
      assert(data_rd2_out == 0);
    end else if (knownnow && A < depth) begin                // R1, W*, Z
      if (rd1_addr == A) assert(data_rd1_out == gnow);
      if (rd2_addr == A) assert(data_rd2_out == gnow);
    end
    // reachability
    cover(wedge && prst_n && wrA && !test_mode && pdin != g);         // normal-mode write
    cover(wedge && prst_n && wrA && test_mode && pdin != g);          // test-mode write
    cover(wedge && prst_n && !test_mode && pcs_n && pwa == A && pdin != g);   // cs_n high: none
    cover(wedge && prst_n && test_mode && !pcs_n && pwr_n && pwa == A && pdin != g);  // wr_n high: none
    cover(!test_mode && !init && test_clk != pclk && known && g != 0);
    cover(knownnow && A == depth - 1 && rd1_addr == A && rd2_addr == A && data_rd1_out != 0 && rst_n);
    cover(knownnow && rd2_addr == A && rd1_addr != A && data_rd2_out != data_rd1_out && rst_n);
    if (rst_mode == 1) cover(wedge && !prst_n && g != 0);    // sync reset on an edge clears a word
    if (rst_mode == 1) cover(!rst_n && known && rd2_addr == A && data_rd2_out != 0);   // sync: held until an edge
    if (depth < (1 << AW))
      cover(wedge && prst_n && !pcs_n && pwa >= depth && rd1_addr >= depth && rd2_addr >= depth);
  end
endmodule
