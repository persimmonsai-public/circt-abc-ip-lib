# DW_arb_2t — two-tier arbiter, priority then round robin

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_arb_2t.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_arb_2t_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Grants one of `n` requesters per cycle in two tiers: first the lowest `prior` value (`p_width` bits per requester), then round robin among the requesters that tie at that value. Supports masking, locking, parking and registered or combinational outputs. There is no ChipWare wrapper: `CW_arbiter_2t` is not provided because its public priority port is named `priority`, a SystemVerilog keyword, which circt-abc's netlist export renames.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `n` | 4 | number of requesters |
| `p_width` | 2 | width of each requester's priority field |
| `park_mode` | 1 | 1: park the grant on `park_index` when nothing is granted; 0: no grant |
| `park_index` | 0 | requester the grant parks on |
| `output_mode` | 1 | 1: registered outputs; 0: combinational outputs |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | asynchronous reset, active low |
| `init_n` | input | 1 | synchronous reset, active low |
| `enable` | input | 1 | 0 withdraws every request and lock |
| `request` | input | `n` | request per requester |
| `prior` | input | `n*p_width` | priority of requester i in `prior[i*p_width +: p_width]` |
| `lock` | input | `n` | lock request per requester (effective for the owner) |
| `mask` | input | `n` | 1 masks the requester |
| `parked` | output | 1 | the grant is parked on `park_index` |
| `granted` | output | 1 | a requester holds the grant |
| `locked` | output | 1 | the owner holds the grant through its lock |
| `grant` | output | `n` | one-hot grant |
| `grant_index` | output | `(n > 1) ? $clog2(n) : 1` | binary index of `grant`, 0 when none |

## Behaviour

- Effective requests: `req = enable ? request & ~mask : 0` (`mask = 1` masks; `enable = 0` withdraws every request and also releases locks) — library-defined.
- Owner: the requester granted by the previous decision (registered); a park is not an owner — library-defined.
- `lock`: when the owner's `lock` bit is high (and `enable = 1`) the owner keeps the grant whatever the requests or masks, and `locked = 1` — library-defined.
- Parking: with no grant, `park_mode = 1` gives `grant = 1 << park_index`, `parked = 1`, `granted = 0`; `park_mode = 0` gives `grant = 0` — library-defined.
- `granted` = a requester (not a park) holds the grant. `grant_index` = binary index of `grant` (granted or parked), 0 when `grant = 0` — library-defined.
- `output_mode = 1`: outputs are registers holding the decision of the last clock edge; `output_mode = 0`: outputs are the current decision (combinational) — library-defined.
- Reset: `rst_n` asynchronous and `init_n` synchronous, both active low: no owner; registered outputs take the no-request decision (parked when `park_mode = 1`) — library-defined.
- Priority (library-defined): lowest `prior` value first, then round robin among the tied requesters: the first after the last granted index (wrapping). The last granted index starts at n-1 (so requester 0 goes first) and moves to every new owner.

## Implementation

- Minimum search over `prior`, tier mask of requesters at the minimum, then a two-pass round-robin pick above the `last` pointer; owner override when locked, then the park mux.
- Owner register plus, for `output_mode = 1`, registers for `grant`, `grant_index`, `parked`, `granted`, `locked`; with `output_mode = 0` the same decision logic drives the outputs directly.
- `last` pointer register (reset to n-1).

## Verification

- Spec: 40,000-cycle random comparison with `DW_arb_2t_ref` (`tests/spec/code_ref.v`, a model written differently). SIM_PASS.
- Netlist: induction does not close (pointer state with unreachable values), so BOUNDED(8) plus gate-level simulation.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `n=4, p_width=2, park_mode=1, park_index=0, output_mode=1` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 112 / 988.4 um^2 |
| `n=5, p_width=1, park_mode=0, park_index=0, output_mode=0` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 74 / 623.1 um^2 |
| `n=8, p_width=3, park_mode=1, park_index=6, output_mode=1` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 264 / 2070.7 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_arb_2t.v`, config `n=4, p_width=2, park_mode=1, park_index=0, output_mode=1`: "enable = 0 does not release a lock" — caught by the spec check (FAIL).

### Formal (phase 1)

- Properties: `tests/formal/code/DW_arb_2t_props.v` (port level, from the contract), harness `tests/formal/code/DW_arb_2t_fv.v`, settings `tests/formal/code/DW_arb_2t.formal.yaml`.
- What they check: the exact decision of every cycle against a ghost model rebuilt from the ports (owner = previous grant, lock / mask / enable, lowest `prior` value tier, then the first tier member after the last granted index (ghost pointer, reset to n-1, moved by every grant), park), so `grant`, `granted`, `parked`, `locked` and `grant_index` are each pinned; output_mode 0/1 timing; rst_n / init_n, pointer back to n-1; and separately grant one-hot or zero, `parked` and `granted` exclusive, a park on `park_index`, `locked` implies `granted`, an unlocked grant goes to an effective requester of the lowest `prior` value. Plus fairness within the tier, from the outputs only: a requester that stays in the lowest tier is granted within n unlocked decisions.
- Configurations: every manifest configuration: n = 4, 5, 8 with p_width 2, 1, 3, park_mode 1/0, park_index 0 and 6, both output modes.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_arb_2t`): PROVEN (abc pdr) and COVERED at all three; n = 4, 5 in seconds; n = 8 in about 5 minutes (timeout raised to 900 s).
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: the existing one (enable = 0 not releasing a lock) and 3 new (`tests/controls.d/formal_arb.yaml`): round robin re-granting the last winner first, the priority tier ignored, init_n putting the pointer at 0 — all caught.

## Example

```verilog
DW_arb_2t #(.n(4), .p_width(2), .park_mode(1), .park_index(0), .output_mode(1))
  u_arb (.clk(clk), .rst_n(rst_n), .init_n(1'b1), .enable(1'b1),
         .request(req), .prior(prior), .lock(lock), .mask(mask),
         .parked(parked), .granted(granted), .locked(locked),
         .grant(grant), .grant_index(gidx));
```
