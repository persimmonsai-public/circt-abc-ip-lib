# DW01_add — adder with carry in/out

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_add.v` (no internal helpers) |
| ChipWare | [CW_add](CW_add.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_add_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `{CO, SUM} = A + B + CI` on unsigned `width`-bit operands. The interface follows the public DesignWare template; the implementation is original.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | addend |
| `B` | input | `width` | addend |
| `CI` | input | 1 | carry in |
| `SUM` | output | `width` | sum, low `width` bits |
| `CO` | output | 1 | carry out |

## Behaviour

- No library-defined choices are listed for this block in [compatibility.md](../compatibility.md).
- Carry polarity: `CI`/`CO` are ordinary active-high carries.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- A single Verilog `+`; the adder architecture is picked by the synthesis flow (circt-abc `--set-adder-arch`, default Brent-Kung).

## Verification

- Spec check: `DW01_add_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=1 | PROVEN | PASS / PASS | 3 / 33.8 um^2 |
| width=8 | PROVEN | PASS / PASS | 30 / 226.5 um^2 |
| width=32 | PROVEN | PASS / PASS | 97 / 880.8 um^2 |
| width=64 | PROVEN | PASS / PASS | 220 / 1805.5 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- Spec: `DW01_add` width=8, "carry-in ignored" (removes `+ {{width{1'b0}}, CI}` in `DW01_add.v`) — caught in `results/controls.md`.
- Netlist: `DW01_add` width32 sky130hd netlist, one gate swapped (`NETLIST_BUGS`) — caught by formal and gate-level simulation.

## Example

```verilog
DW01_add #(.width(8)) u0 (.A(a), .B(b), .CI(ci), .SUM(sum), .CO(co));
```
