#!/usr/bin/env python3
"""Rewrite a public liberty into the dialect circt-abc's readers accept.

circt-abc was built against one commercial PDK and its liberty readers
encode that library's conventions. Public libraries describe the same
cells differently, so this script produces a *synthesis view* -- same
cells, same functions, same areas -- rather than patching circt-abc:

  1. `direction : "input";` -> `direction : input;`  (the stub generator
     only accepts the unquoted spelling; liberty treats both alike).
  2. `nextstate_type : data;` is added to the pin a flip-flop's
     `next_state` names, when that is a bare pin. The register mapper
     identifies the D pin only by this attribute, which sky130 and
     Nangate omit.
  3. A flip-flop's complementary output (function == the ff group's
     second state variable, e.g. QN = "IQN") is dropped. The register
     mapper only accepts single-output flops; netlists that leave QN
     unconnected are still legal instances of the real cell.
  4. Quotes are stripped from cell/pin/ff group names
     (`ff ("IQ" , "IQN")` -> `ff (IQ,IQN)`): circt-abc's reader keeps
     them, so `"IQ"` would never equal the Q pin's function `IQ`.
  5. Cells matching any --drop regex are removed (dont_use: power-
     management, probe, tap/fill cells that real flows never map to).

Usage: normalize_liberty.py <in.lib> <out.lib> [--drop REGEX ...]
"""
import argparse
import re

CELL_RE = re.compile(r'^\s*cell\s*\(\s*"?([A-Za-z0-9_]+)"?\s*\)')


def groups(lines, start, depth0):
    """Yield (begin, end) line spans of the direct child groups of the group
    whose body starts at `start` at brace depth `depth0`."""
    depth, i, begin = depth0, start, None
    while i < len(lines):
        opens, closes = lines[i].count("{"), lines[i].count("}")
        if depth == depth0 and opens:
            begin = i
        depth += opens - closes
        if begin is not None and depth == depth0:
            yield begin, i
            begin = None
        if depth < depth0:
            return
        i += 1


def fix_cell(cell):
    """cell: list of lines of one cell group (first line opens it)."""
    text = "".join(cell)
    ff = re.search(r'\bff\s*\(\s*"?(\w+)"?\s*,\s*"?(\w+)"?\s*\)', text)
    if not ff:
        return cell
    state_n = ff.group(2)
    ns = re.search(r'next_state\s*:\s*"?\s*([A-Za-z_]\w*)\s*"?\s*;', text)
    data_pin = ns.group(1) if ns else None
    out, drop = [], set()
    for b, e in groups(cell, 1, 1):
        head = cell[b]
        m = re.match(r'^\s*pin\s*\(\s*"?(\w+)"?\s*\)', head)
        if not m:
            continue
        body = "".join(cell[b:e + 1])
        if re.search(r'direction\s*:\s*output', body) and \
           re.search(r'function\s*:\s*"?\s*' + re.escape(state_n) + r'\s*"?\s*;', body):
            drop.update(range(b, e + 1))
        elif m.group(1) == data_pin and "nextstate_type" not in body:
            cell[b] = head.rstrip("\n") + "\n" + "\t\tnextstate_type : data;\n"
    for i, line in enumerate(cell):
        if i not in drop:
            out.append(line)
    return out


def unquote(line):
    line = re.sub(r'^(\s*direction\s*:\s*)"(\w+)"\s*;', r'\1\2;', line)
    line = re.sub(r'^(\s*(?:cell|pin|bus|bundle)\s*\(\s*)"(\w+)"(\s*\))', r'\1\2\3', line)
    return re.sub(r'^(\s*ff\s*\(\s*)"?(\w+)"?\s*,\s*"?(\w+)"?(\s*\))', r'\1\2,\3\4', line)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--drop", action="append", default=[])
    a = ap.parse_args()
    drops = [re.compile(p) for p in a.drop]
    lines = [unquote(l) for l in open(a.src)]
    out, i, dropped, fixed = [], 0, 0, 0
    while i < len(lines):
        m = CELL_RE.match(lines[i])
        if not m:
            out.append(lines[i])
            i += 1
            continue
        depth, j = 0, i
        while True:
            depth += lines[j].count("{") - lines[j].count("}")
            if depth <= 0 and "{" in "".join(lines[i:j + 1]):
                break
            j += 1
        cell = lines[i:j + 1]
        i = j + 1
        if any(p.search(m.group(1)) for p in drops):
            dropped += 1
            continue
        new = fix_cell(list(cell))
        fixed += new != cell
        out.extend(new)
    open(a.dst, "w").writelines(out)
    print(f"{a.dst}: dropped {dropped} cells, normalized {fixed} flop cells")


if __name__ == "__main__":
    main()
