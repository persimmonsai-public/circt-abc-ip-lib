#!/usr/bin/env bash
# Stage the public liberty files this library is tested against.
#
# Both come from OpenSTA's examples (shipped inside OpenROAD):
#   sky130hd  -- SkyWater SKY130 sky130_fd_sc_hd, tt corner (Apache-2.0)
#   nangate45 -- Nangate 45nm Open Cell Library, typical (open-cell license)
# Set OPENSTA_EXAMPLES to a directory holding sky130hd_tt.lib.gz and
# nangate45_typ.lib.gz (github.com/The-OpenROAD-Project/OpenSTA, examples/,
# or src/sta/examples/ in an OpenROAD checkout).
#
# The files are not committed (see .gitignore): fetch them, don't vendor.
# normalize_liberty.py turns each into the synthesis view circt-abc reads;
# its header lists every rewrite.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
EX=${OPENSTA_EXAMPLES:?set OPENSTA_EXAMPLES to the OpenSTA examples directory}
mkdir -p "$HERE/sky130hd" "$HERE/nangate45"
gunzip -c "$EX/sky130hd_tt.lib.gz" > "$HERE/sky130hd/sky130hd_tt.orig.lib"
gunzip -c "$EX/nangate45_typ.lib.gz" > "$HERE/nangate45/nangate45_typ.orig.lib"
# sky130hd dont_use set, following OpenROAD-flow-scripts' sky130hd platform.
python3 "$HERE/normalize_liberty.py" "$HERE/sky130hd/sky130hd_tt.orig.lib" "$HERE/sky130hd/sky130hd_tt.lib" \
  --drop lpflow_ --drop probe --drop __tap --drop __fill --drop __decap --drop __diode \
  --drop __conb --drop __macro_sparecell --drop __dlygate --drop __dlymetal --drop __clkdlybuf
python3 "$HERE/normalize_liberty.py" "$HERE/nangate45/nangate45_typ.orig.lib" "$HERE/nangate45/nangate45_typ.lib" \
  --drop '^ANTENNA' --drop '^FILL' --drop '^LOGIC[01]' --drop '^TAPCELL'
rm -f "$HERE"/*/*.orig.lib
