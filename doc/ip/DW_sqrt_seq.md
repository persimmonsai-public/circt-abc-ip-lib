# DW_sqrt_seq — sequential (multi-cycle) integer square root

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_sqrt_seq.v` (self-contained, no helpers) |
| ChipWare | [CW_sqrt_seq](CW_sqrt_seq.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_sqrt_seq_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `root = floor(sqrt(a))` over several clock cycles. With `tc_mode = 1`
`a` is two's complement and the root of |a| is returned (DW_sqrt's library
choice for negative inputs). The start/hold/complete handshake is the one
documented in `DW_mult_seq.v` (see [DW_mult_seq](DW_mult_seq.md)).
`DW_sqrt_seq_inst.vhd` omits `num_cyc` from its generic map, but the Verilog
template passes it and ChipWare lists it; it is provided.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 6 | width of `a` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement (root of \|a\|) |
| `num_cyc` | 3 | cycles per operation; legal 3 to (width+1)/2 (family page) |
| `rst_mode` | 0 | 0 = asynchronous, 1 = synchronous reset (`rst_n` active low) |
| `input_mode` | 1 | 1 = `a` registered at the start edge; 0 = read directly |
| `output_mode` | 1 | 1 = `root` is a result register; 0 = working register drives it |
| `early_start` | 0 | 1 = first step runs in the start cycle on the live operand |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `hold` | input | 1 | 1 freezes an operation in progress |
| `start` | input | 1 | 1 at a rising edge starts a new operation |
| `a` | input | `width` | radicand |
| `complete` | output | 1 | 1 when no operation is in progress |
| `root` | output | `(width+1)/2` | `floor(sqrt(a))` (of \|a\| when `tc_mode = 1`) |

## Behaviour

- Handshake (library-defined, as DW_mult_seq): `start` starts a new operation and aborts one in progress, winning over `hold`; `hold = 1` freezes an operation; `complete = 1` whenever no operation is in progress, including after reset.
- Latency with `hold` low: started at edge t, complete after edge t + num_cyc − 1 (`early_start = 0`) or t + num_cyc − 2 (`early_start = 1`).
- `input_mode = 0`: `a` must be stable until `complete` (and while the result is read with `output_mode = 0`), otherwise the result is undefined.
- `output_mode = 1`: `root` is loaded on completion and holds the last result (0 after reset); `output_mode = 0`: valid only while `complete = 1` after an operation.
- `tc_mode = 1` and a < 0: root of |a| (library-defined).
- `rst_mode`: 0 = asynchronous, 1 = synchronous, `rst_n` active low.

## Implementation

- Digit-by-digit (restoring) square root, K = ceil(R / (num_cyc − 1)) root bits per step, R = (width+1)/2.

## Verification

- Spec: `DW_sqrt_seq_ref` in `tests/spec/dp_ref.v`, 20,000-cycle random simulation with biased `start` (0.12) / `hold` (0.25), spec hook `dp:seq_spec` (`flow/hooks/dp.py`: sticky operands for `input_mode = 0`, coverage floor of 1 completed result in 50 cycles).
- Netlist: 8-cycle bounded proof from reset plus 20,000-cycle gate-level simulation (induction does not close on `_seq` state).

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, tc_mode=0, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 139 / 1343.8 um² |
| width=9, tc_mode=1, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 184 / 1496.4 um² |
| width=6, tc_mode=1, num_cyc=3, rst_mode=1, input_mode=0, output_mode=0, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 92 / 719.4 um² |
| width=16, tc_mode=0, num_cyc=5, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 213 / 1936.9 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_sqrt_seq.v` | early_start latency off by one | width=9, tc_mode=1, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_sqrt_seq_props.v` (port level, from the contract), harness `tests/formal/dp/DW_sqrt_seq_fv.v`, settings `tests/formal/dp/DW_sqrt_seq.formal.yaml`.
- What they check: the `_seq` handshake as for DW_mult_seq (`complete` against a ghost step counter: falls at `start`, rises num_cyc − 1 − early_start un-held edges later, `hold` freezes, `start` aborts and wins over `hold`, 1 when idle and after reset); `root` = 0 after reset; `output_mode = 1`: `root` changes only at a completion and holds the last result; `output_mode = 0`: checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1`, `root = 0` while `rst_n` is low; the root of the operand captured at `start` by its definition root² ≤ m < (root + 1)², m = a or |a| (tc_mode = 1). With input_mode = 0 the result is checked only while `a` kept its start-cycle value (the stability rule is not assumed).
- Configurations: all four manifest ones, {8, 0, 3, 0, 1, 1, 0}, {9, 1, 4, 1, 1, 0, 1}, {6, 1, 3, 1, 0, 0, 0}, {16, 0, 5, 0, 0, 1, 0} (width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_sqrt_seq`): PROVEN (abc pdr, no helper invariants, at most 17 s) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: early_start latency off by one (`tests/controls.d/dp.yaml`); tc_mode = 1 rooting the bit pattern instead of |a|, hold ignored, output_mode = 1 register loaded at every step (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example

```verilog
DW_sqrt_seq #(.width(8), .tc_mode(0), .num_cyc(3), .rst_mode(0),
              .input_mode(1), .output_mode(1), .early_start(0))
  u0 (.clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a),
      .complete(complete), .root(root));
```
