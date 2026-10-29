# CW_sum — vector adder of nI words with selectable sign extension

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/cw/CW_sum.v` (no internal helpers) |
| ChipWare | none |
| Interface source | chisel-chipware interface tables (github.com/SingularityKChen/chisel-chipware, Apache-2.0; see [NOTICE](../../NOTICE)) |
| Verification status | Regressed 2026-10-27 |

## Function

Adds the `nI` words packed in `A` (word i is `A[i*wAi +: wAi]`). Each word is zero-extended (`TC` = 0) or sign-extended (`TC` = 1) and the sum is taken mod 2^`wZ`. Unlike `DW02_sum`, ChipWare's part has a `TC` input and an independent output width `wZ`, so it is implemented natively rather than wrapped.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `nI` | `2` | number of input words |
| `wAi` | `8` | width of each input word |
| `wZ` | `8` | output width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `nI*wAi` | packed input words, word i at `A[i*wAi +: wAi]` |
| `TC` | input | 1 | 1 = words are two's complement (sign-extended), 0 = unsigned (zero-extended) |
| `Z` | output | `wZ` | sum of the words mod 2^`wZ` |

## Behaviour

- `Z` wraps mod 2^`wZ`; there is no overflow output.
- Each word is extended to max(`wZ`, `wAi`) bits before summing, then the low `wZ` bits are taken (from the RTL).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Behavioural loop of `+` over the words in an internal width max(`wZ`, `wAi`); the adder structure is left to circt-abc.
- Native ChipWare implementation (no DesignWare counterpart is wrapped).

## Verification

- Spec check: `CW_sum_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| nI=2, wAi=8, wZ=8 | PROVEN | PASS / PASS | 25 / 195.2 um^2 |
| nI=5, wAi=8, wZ=12 | PROVEN | PASS / PASS | 124 / 983.4 um^2 |
| nI=4, wAi=16, wZ=16 | PROVEN | PASS / PASS | 146 / 1293.7 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
CW_sum #(.nI(2), .wAi(8), .wZ(8)) u0 (.A(a), .TC(tc), .Z(z));
```
