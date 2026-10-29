# DW_thermdec — binary to thermometer decoder with enable

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_thermdec.v` |
| ChipWare | [CW_thermdec](CW_thermdec.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_thermdec_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Decodes a `width`-bit binary value into a 2^`width`-bit thermometer code: `a = k` sets the `k+1` low bits of `b`. `en = 0` clears `b`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 3 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `en` | input | 1 | enable, active high |
| `a` | input | `width` | binary input |
| `b` | output | `(1<<width)` | thermometer code |

## Behaviour

- Library-defined fill rule: `b[i] = en & (i <= a)` (the exact rule is not public). `a = 0` with `en = 1` gives `b = 1`, never all zero.

## Implementation

- `~(({N{1'b1}} << a) << 1)`, gated by `en` (written to avoid an `a+1` overflow).

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_thermdec_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=3 | PROVEN | PASS / PASS | 13 / 52.6 um^2 |
| width=5 | PROVEN | PASS / PASS | 50 / 241.5 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_thermdec #(.width(3)) u0 (.en(en), .a(a), .b(therm));
```
