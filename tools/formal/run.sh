#!/usr/bin/env bash
# Run a command in the formal-tools container with the repository mounted at
# /work, as the calling user (files it writes stay owned by you).
#
#   tools/formal/run.sh build                 # build (or rebuild) the image
#   tools/formal/run.sh check                 # versions + the smoke proof
#   tools/formal/run.sh <command> [args...]   # e.g. sby -f tests/formal/smoke/smoke.sby
#   tools/formal/run.sh                       # interactive shell
#
# ENGINE=podman uses podman instead of docker. IMAGE overrides the tag.
set -euo pipefail
ENGINE=${ENGINE:-docker}
IMAGE=${IMAGE:-circt-abc-ip-lib-formal:2026-09-01}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)

if [[ ${1:-} == build ]]; then
  exec "$ENGINE" build -t "$IMAGE" -f "$ROOT/tools/formal/Dockerfile" "$ROOT/tools/formal"
fi
if [[ ${1:-} == check ]]; then
  # Versions, then the smoke proof (every task must PASS), then a broken
  # copy of the same counter (the PDR and BMC tasks must FAIL).
  set -- bash -c 'set -e
    echo "OSS CAD Suite $OCS_DATE"
    yosys -V; echo "sby $(sby --version 2>/dev/null || echo present)"
    yices-smt2 --version | head -1; echo "bitwuzla $(bitwuzla --version)"; z3 --version
    iverilog -V 2>/dev/null | head -1; verilator --version
    cd tests/formal/smoke
    sby -f smoke.sby >/dev/null 2>&1 || true
    bad=0
    for t in pdr kind_yices kind_bitwuzla bmc_z3 cover; do
      s=$(head -c 4 smoke_$t/status 2>/dev/null || echo MISSING)
      echo "smoke $t: $s"; [ "$s" = PASS ] || bad=1
    done
    m=$(mktemp -d); cp smoke.sby smoke_cnt.v "$m"; cd "$m"
    sed -i "s/assert(q <= 4.d9);/assert(q <= 4'"'"'d8);/" smoke_cnt.v
    sby -f smoke.sby pdr bmc_z3 >/dev/null 2>&1 || true
    for t in pdr bmc_z3; do
      s=$(head -c 4 smoke_$t/status 2>/dev/null || echo MISSING)
      echo "mutant $t: $s (want FAIL)"; [ "$s" = FAIL ] || bad=1
    done
    rm -rf "$m"
    [ $bad = 0 ] && echo "formal toolchain OK" || { echo "formal toolchain BROKEN"; exit 1; }'
fi
TTY=()
[[ -t 0 && -t 1 ]] && TTY=(-it)
user=(--user "$(id -u):$(id -g)")
[[ $ENGINE == podman ]] && user=(--userns=keep-id)
exec "$ENGINE" run --rm "${TTY[@]}" "${user[@]}" -e HOME=/tmp \
  -v "$ROOT:/work" -w /work "$IMAGE" "${@:-bash}"
