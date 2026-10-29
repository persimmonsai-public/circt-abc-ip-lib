# DW01_csa — carry-save adder (3:2 compressor row)

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_csa.v` (no internal helpers) |
| ChipWare | [CW_csa](CW_csa.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_csa_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Reduces three `width`-bit operands plus a carry-in to a sum vector and a carry vector, such that `a + b + c + ci == sum + carry + (co << width)`. `sum` is the bitwise XOR of `a`, `b`, `c`; `carry` holds the majority bits already shifted one place, with `ci` in bit 0.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | operand |
| `b` | input | `width` | operand |
| `c` | input | `width` | operand |
| `ci` | input | 1 | carry in (enters `carry[0]`) |
| `carry` | output | `width` | `{maj(a,b,c)[width-2:0], ci}` |
| `sum` | output | `width` | `a ^ b ^ c` |
| `co` | output | 1 | `maj(a,b,c)[width-1]` |

## Behaviour

- Carry alignment: `carry = {maj[w-2:0], ci}` (pre-shifted), `co = maj[w-1]` (library-defined).
- Port names are lowercase, as in the public interface.
- `width` = 1: `carry = ci`.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- One row of full adders (XOR for `sum`, majority for the carries); no carry propagation.

## Verification

- Spec check: `DW01_csa_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=1 | PROVEN | PASS / PASS | 3 / 33.8 um^2 |
| width=16 | PROVEN | PASS / PASS | 33 / 540.5 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_csa #(.width(8)) u0 (.a(a), .b(b), .c(c), .ci(ci), .carry(carry), .sum(sum), .co(co));
```
