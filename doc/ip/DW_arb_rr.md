# DW_arb_rr — round-robin arbiter

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW_arb_rr.v` |
| ChipWare | [CW_arbiter_rr](CW_arbiter_rr.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_arb_rr_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Grants one of `n` requesters per cycle in round-robin order: the first effective request after the last granted index wins, so a requester that keeps requesting is granted again only after the others had a turn. No lock or park. `grant_index` is encoded according to `index_mode`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `n` | 4 | number of requesters |
| `output_mode` | 1 | 1: registered outputs; 0: combinational outputs |
| `index_mode` | 0 | encoding of `grant_index` (see Behaviour) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | asynchronous reset, active low |
| `init_n` | input | 1 | synchronous reset, active low |
| `enable` | input | 1 | 0 withdraws every request |
| `request` | input | `n` | request per requester |
| `mask` | input | `n` | 1 masks the requester |
| `granted` | output | 1 | some requester is granted |
| `grant` | output | `n` | one-hot grant |
| `grant_index` | output | `$clog2(n + (index_mode % 2))` | index of the grant, per `index_mode` |

## Behaviour

- Effective requests: `req = enable ? request & ~mask : 0` (`mask = 1` masks) — library-defined.
- Rotation (library-defined): the first effective request after the last granted index (wrapping) wins; the pointer starts at n-1 (so requester 0 goes first) and moves on every grant.
- `grant_index` (`index_mode` as chisel-chipware describes it): 0/1 position+1, 0 for none (mode 0's port is `ceil(log2 n)` bits, so n wraps to 0); 2 position, 0 for none; 3 position, all ones for none. Port width `ceil(log2(n + index_mode % 2))`, from the template comment.
- `output_mode = 1`: outputs registered (the decision of the last clock edge); 0: current decision — library-defined.
- Reset (library-defined): `rst_n` asynchronous and `init_n` synchronous, both active low: pointer back to n-1, registered outputs to "nothing granted".

## Implementation

- Two-pass search (above `last`, then from 0) over the effective requests; `last` pointer register; output registers for `output_mode = 1`.

## Verification

- Spec: 40,000-cycle random comparison with `DW_arb_rr_ref` (`tests/spec/code_ref.v`, a model written differently). SIM_PASS.
- Netlist: induction does not close (pointer state with unreachable values), so BOUNDED(8) plus gate-level simulation.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `n=4, output_mode=1, index_mode=0` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 37 / 401.6 um^2 |
| `n=5, output_mode=0, index_mode=1` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 39 / 301.5 um^2 |
| `n=8, output_mode=1, index_mode=3` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 84 / 825.8 um^2 |
| `n=3, output_mode=0, index_mode=2` | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 23 / 182.7 um^2 |

ChipWare: `CW_arbiter_rr`'s `grant_index` width follows chisel-chipware (`index_mode == 1 ? ceil(log2(n+1)) : ceil(log2 n)`), which differs from the DW template for `index_mode = 3`; the wrapper truncates.

Planted bugs (`tests/controls.d/code.yaml`):

- `DW_arb_rr.v`, config `n=4, output_mode=1, index_mode=0`: "round robin re-grants the last winner first" — caught by the spec check (FAIL).

### Formal (phase-0 pilot)

- Properties: `tests/formal/code/DW_arb_rr_props.v` (port level, from the contract), harness `tests/formal/code/DW_arb_rr_fv.v`.
- What they check: the rotation rule exactly (a ghost last-granted pointer rebuilt from the outputs); grant one-hot or zero; granted = |grant; grant_index for every index_mode; output_mode 0/1 timing; reset/init; bounded wait: a requester whose effective request stays up is granted within n decisions.
- Configurations: every manifest configuration: n = 4, 5, 8, 3 with both output modes and index modes 0–3.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_arb_rr`): PROVEN (abc pdr) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2: last winner re-granted first, pointer never moving to requester 0 — both caught.

## Example

```verilog
DW_arb_rr #(.n(4), .output_mode(1), .index_mode(0))
  u_arb (.clk(clk), .rst_n(rst_n), .init_n(1'b1), .enable(1'b1),
         .request(req), .mask(mask), .granted(granted), .grant(grant),
         .grant_index(gidx));
```
