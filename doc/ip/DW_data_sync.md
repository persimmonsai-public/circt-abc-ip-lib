# DW_data_sync — data-bus synchronizer with acknowledge and optional pending word

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem (manifest category `cdc`) |
| RTL | `rtl/dw/DW_data_sync.v` plus `DW_sync` (two instances) |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_data_sync_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Carries a `width`-bit word from `clk_s` to `clk_d` with a library-defined
toggle handshake. A send captures `data_s` into a holding register and flips
a request toggle that crosses through a `DW_sync`; the destination loads
`data_d`, pulses `data_avail_d` and returns an acknowledge toggle through a
second `DW_sync`. While busy, the source can keep one pending word
(`pend_mode 1`).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `pend_mode` | 0 | 1: a busy source keeps one further send pending; 0: it drops the send |
| `ack_delay` | 1 | 0: acknowledge = the synchronized request; 1: its `clk_d`-registered copy (after `data_d` is loaded) |
| `f_sync_type` | 2 | synchronizer type of the forward (request) crossing |
| `r_sync_type` | 2 | synchronizer type of the reverse (acknowledge) crossing |
| `tst_mode` | 0 | passed to both `DW_sync` instances |
| `verif_en` | 1 | accepted and ignored |
| `send_mode` | 0 | send detection: 0 every cycle with `send_s = 1`; 1 rising edge; 2 falling edge; 3 any edge |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_s` | input | 1 | source clock |
| `rst_s_n` | input | 1 | source asynchronous reset, active low |
| `init_s_n` | input | 1 | source synchronous reset, active low |
| `send_s` | input | 1 | send request (see `send_mode`) |
| `data_s` | input | `width` | source data |
| `clk_d` | input | 1 | destination clock |
| `rst_d_n` | input | 1 | destination asynchronous reset, active low |
| `init_d_n` | input | 1 | destination synchronous reset, active low |
| `test` | input | 1 | scan test input, to the `DW_sync` instances |
| `empty_s` | output | 1 | source idle (`!busy`) |
| `full_s` | output | 1 | busy and no further send can be kept |
| `done_s` | output | 1 | one-cycle pulse: acknowledge arrived |
| `data_avail_d` | output | 1 | one-cycle pulse: new `data_d` |
| `data_d` | output | `width` | received data |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- `send_mode` works like `DW_pulse_sync`'s `pulse_mode`: 0 every `clk_s` cycle with `send_s = 1`, 1 rising edge, 2 falling edge, 3 any edge.
- An idle source launches a send: captures `data_s` into the holding register, flips the request toggle and becomes busy. A send in the cycle the acknowledge arrives, with nothing pending, launches at once.
- A busy source keeps one pending word (with its data) with `pend_mode 1`, or drops the send (`pend_mode 0`, or a pending word already held).
- Destination: each request-toggle change seen loads the holding register into `data_d` and pulses `data_avail_d` (both from `clk_d` flops).
- Acknowledge as in `DW_pulseack_sync`: the synchronized request (`ack_delay 0`) or its `clk_d`-registered copy (`ack_delay 1`), returned through `DW_sync` (`r_sync_type`). When it arrives, `done_s` pulses for one cycle and the pending word, if any, is launched; otherwise the source becomes idle.
- `empty_s = !busy`; `full_s` = busy and no further send can be kept (`pend_mode 0`, or a word already pending).
- With `ack_delay 0` the acknowledge leaves before `data_d` is loaded, so a source clock much faster than the destination's can replace the holding register first. Use `ack_delay 1` there.
- Simulation is zero-delay; metastability is not modelled.
- `rst_*_n` asynchronous, `init_*_n` synchronous, per domain. `verif_en` is ignored.

## Implementation

- Source domain: holding and pending registers, send-edge detector, request toggle, busy/pending flags, acknowledge-edge detector, `done_s` flop.
- Two 1-bit `DW_sync` instances: request into `clk_d` (`f_sync_type`), acknowledge into `clk_s` (`r_sync_type`), both with `verif_en = 0`.
- Destination domain: toggle-history flop, `data_avail_d` flop, `data_d` register.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_data_sync_ref` in `tests/spec/mem_ref.v` (handshake written as an explicit state machine), random simulation with clock half periods 5/7 and 7/3 ns as variants; `send_s` bias 0.3. Coverage (fewest steps at 1): empty_s 3445, full_s 14449, done_s 5600, data_avail_d 4935.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, pend_mode=0, ack_delay=1, f_sync_type=2, r_sync_type=2, tst_mode=0, verif_en=1, send_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 63 / 929.6 um^2 |
| width=8, pend_mode=1, ack_delay=1, f_sync_type=3, r_sync_type=2, tst_mode=0, verif_en=1, send_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 103 / 1412.6 um^2 |
| width=12, pend_mode=1, ack_delay=0, f_sync_type=2, r_sync_type=1, tst_mode=1, verif_en=1, send_mode=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 153 / 1900.6 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`): "a pending word is overwritten by a later send" in `DW_data_sync.v` (pend_mode=1, send_mode=1) — caught (spec FAIL). The `DW_sync.v` bug "falling-edge first stage of f_sync_type 1 bypassed" (run on `DW_sync`) touches a file this block uses.

## Example

```verilog
DW_data_sync #(.width(8), .pend_mode(0), .ack_delay(1), .f_sync_type(2),
               .r_sync_type(2), .tst_mode(0), .verif_en(1), .send_mode(0)) u0 (
  .clk_s(clk_s), .rst_s_n(rst_s_n), .init_s_n(1'b1), .send_s(send_s), .data_s(data_s),
  .clk_d(clk_d), .rst_d_n(rst_d_n), .init_d_n(1'b1), .test(1'b0),
  .empty_s(empty_s), .full_s(full_s), .done_s(done_s),
  .data_avail_d(data_avail_d), .data_d(data_d));
```
