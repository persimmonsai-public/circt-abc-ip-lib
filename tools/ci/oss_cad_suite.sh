#!/usr/bin/env bash
# Install the OSS CAD Suite release pinned in tools/formal/Dockerfile (the
# same tools the formal container uses) into <dir>, unless it is already
# there, and check its sha256.
#
#   tools/ci/oss_cad_suite.sh <dir>        # then put <dir>/oss-cad-suite/bin on PATH
set -euo pipefail
DIR=${1:?usage: oss_cad_suite.sh <dir>}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DATE=$(sed -n 's/^ARG OCS_DATE=//p' "$ROOT/tools/formal/Dockerfile")
SHA=$(sed -n 's/^ARG OCS_SHA256=//p' "$ROOT/tools/formal/Dockerfile")
[[ -n $DATE && -n $SHA ]] || { echo "OCS_DATE/OCS_SHA256 not found in tools/formal/Dockerfile" >&2; exit 1; }
if [[ -x $DIR/oss-cad-suite/bin/yosys && $(cat "$DIR/oss-cad-suite/.ocs_date" 2>/dev/null) == "$DATE" ]]; then
  echo "OSS CAD Suite $DATE already in $DIR"; exit 0
fi
mkdir -p "$DIR"
TGZ="$DIR/ocs.tgz"
curl -fsSL -o "$TGZ" \
  "https://github.com/YosysHQ/oss-cad-suite-build/releases/download/$DATE/oss-cad-suite-linux-x64-${DATE//-/}.tgz"
echo "$SHA  $TGZ" | sha256sum -c -
rm -rf "$DIR/oss-cad-suite"
tar -xzf "$TGZ" -C "$DIR"
rm "$TGZ"
echo "$DATE" > "$DIR/oss-cad-suite/.ocs_date"
echo "OSS CAD Suite $DATE installed in $DIR"
