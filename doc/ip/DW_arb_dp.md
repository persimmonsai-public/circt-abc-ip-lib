# DW_arb_dp — arbiter, dynamic priority

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_arb_dp.v` |
| ChipWare | [CW_arbiter_dp](CW_arbiter_dp.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_arb_dp_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Grants one of `n` requesters per cycle by a run-time priority per requester (`prior`): the lowest priority value wins, ties go to the lowest index. Supports masking, locking, parking and registered or combinational outputs.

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
| `prior` | input | `n*((n > 1) ? $clog2(n) : 1)` | priority of requester i in `prior[i*ceil(log2 n) +: ceil(log2 n)]` |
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
- Priority: lowest `prior` value wins (`prior[i*ceil(log2 n) +: ceil(log2 n)]`), ties to the lowest index — library-defined.

## Implementation

- A linear minimum search over the effective requests' `prior` fields, overridden by the owner when locked, then the park mux.
- Owner register plus, for `output_mode = 1`, registers for `grant`, `grant_index`, `parked`, `granted`, `locked`; with `output_mode = 0` the same decision logic drives the outputs directly.

## Verification

- Spec: 40,000-cycle random comparison with `DW_arb_dp_ref` (`tests/spec/code_ref.v`, a model written differently). SIM_PASS.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `n=4, park_mode=1, park_index=0, output_mode=1` | SIM_PASS | PASS / PASS | 72 / 691.9 um^2 |
| `n=5, park_mode=0, park_index=0, output_mode=0` | SIM_PASS | PASS / PASS | 104 / 773.2 um^2 |
| `n=8, park_mode=1, park_index=3, output_mode=1` | SIM_PASS | PASS / PASS | 199 / 1624.1 um^2 |

- No planted bug in `tests/controls.d/code.yaml` targets this block or the files it uses.

### Formal (phase 1)

- Properties: `tests/formal/code/DW_arb_dp_props.v` (port level, from the contract), harness `tests/formal/code/DW_arb_dp_fv.v`, settings `tests/formal/code/DW_arb_dp.formal.yaml`.
- What they check: the exact decision of every cycle against a ghost model rebuilt from the ports (owner = previous grant, lock / mask / enable, lowest `prior` value wins, ties to the lowest index, park), so `grant`, `granted`, `parked`, `locked` and `grant_index` are each pinned; output_mode 0/1 timing; rst_n / init_n; and separately grant one-hot or zero, `parked` and `granted` exclusive, a park on `park_index`, `locked` implies `granted`, an unlocked grant goes to an effective requester with no lower `prior` value (and no lower index at an equal value) among the effective requests.
- Configurations: every manifest configuration: n = 4, 5, 8 with park_mode 1/0, park_index 0 and 3, both output modes.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_arb_dp`): PROVEN (abc pdr) and COVERED at all three; a few seconds per configuration.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2, both new (`tests/controls.d/formal_arb.yaml`): ties going to the highest index, the park becoming an owner — both caught.

## Example

```verilog
DW_arb_dp #(.n(4), .park_mode(1), .park_index(0), .output_mode(1))
  u_arb (.clk(clk), .rst_n(rst_n), .init_n(1'b1), .enable(1'b1),
         .request(req), .prior(prior), .lock(lock), .mask(mask),
         .parked(parked), .granted(granted), .locked(locked),
         .grant(grant), .grant_index(gidx));
```
