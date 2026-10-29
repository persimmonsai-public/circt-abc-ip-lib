# DW_arb_fcfs — arbiter, first come first served

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_arb_fcfs.v` |
| ChipWare | [CW_arbiter_fcfs](CW_arbiter_fcfs.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_arb_fcfs_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Grants one of `n` requesters per cycle in order of arrival: the owner keeps the grant while it requests, otherwise the oldest effective request wins. Supports masking, locking, parking and registered or combinational outputs.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `n` | 4 | number of requesters |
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
- Order (library-defined): the owner keeps the grant while its effective request stays high; otherwise the oldest request wins. Age starts in the cycle the effective request rises (or is unmasked); same-cycle arrivals are ordered by index (lowest first); a dropped or masked request loses its place.
- Reset also clears the arrival ages.

## Implementation

- An `n*n` "older than" relation register plus last cycle's effective requests; newcomers are placed after all pending requests, then the winner is the request older than every other.
- Owner register plus, for `output_mode = 1`, registers for `grant`, `grant_index`, `parked`, `granted`, `locked`; with `output_mode = 0` the same decision logic drives the outputs directly.

## Verification

- Spec: 40,000-cycle random comparison with `DW_arb_fcfs_ref` (`tests/spec/code_ref.v`, a model written with arrival timestamps). SIM_PASS.
- Netlist: induction does not close (age state with unreachable values), so BOUNDED(8) plus gate-level simulation.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `n=4, park_mode=1, park_index=0, output_mode=1` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 116 / 1262.5 um^2 |
| `n=5, park_mode=0, park_index=0, output_mode=0` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 148 / 1451.4 um^2 |
| `n=8, park_mode=1, park_index=2, output_mode=0` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 339 / 3350.7 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_arb_fcfs.v`, config `n=4, park_mode=1, park_index=0, output_mode=1`: "simultaneous arrivals ordered highest index first" — caught by the spec check (FAIL).

### Formal (phase 1)

- Properties: `tests/formal/code/DW_arb_fcfs_props.v` (port level, from the contract), harness `tests/formal/code/DW_arb_fcfs_fv.v`, settings `tests/formal/code/DW_arb_fcfs.formal.yaml`.
- What they check: the exact decision of every cycle against a ghost model rebuilt from the ports (owner = previous grant, lock / mask / enable, the owner holds while it requests, else the oldest request wins, with the arrival order kept as a ghost pairwise "arrived before" relation built from the contract's age rules (new arrivals after every waiting one, same-cycle arrivals by index, a dropped / masked / disabled request loses its place), park), so `grant`, `granted`, `parked`, `locked` and `grant_index` are each pinned; output_mode 0/1 timing; rst_n / init_n, ages cleared; and separately grant one-hot or zero, `parked` and `granted` exclusive, a park on `park_index`, `locked` implies `granted`, an unlocked grant goes to an effective requester. Plus bounded overtaking, from the outputs only: while a request stays up and waits, at most n-1 new owners are granted before it.
- Configurations: every manifest configuration: n = 4, 5, 8 with park_mode 1/0, park_index 0 and 2, both output modes.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_arb_fcfs`): PROVEN (abc pdr) and COVERED at all three; n = 4, 5 in seconds; n = 8 in about 7 minutes (timeout raised to 900 s). A first ghost written as a rank per waiting request proved n = 4, 5 but did not close at n = 8 within 10 minutes.
- `CW_arbiter_fcfs` (`rtl/cw/CW_arbiter_fcfs.v`) is a pure port wrapper over this block with `init_n = enable = 1` tied; the proof covers it at the same parameters (the properties hold for every `init_n` / `enable` sequence, so also for the tied one).
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: the existing one (simultaneous arrivals ordered highest index first) and 2 new (`tests/controls.d/formal_arb.yaml`): the owner not keeping the grant while it requests, a masked or disabled request keeping its place — all caught.

## Example

```verilog
DW_arb_fcfs #(.n(4), .park_mode(1), .park_index(0), .output_mode(1))
  u_arb (.clk(clk), .rst_n(rst_n), .init_n(1'b1), .enable(1'b1),
         .request(req), .lock(lock), .mask(mask), .parked(parked),
         .granted(granted), .locked(locked), .grant(grant), .grant_index(gidx));
```
