# Formal-verification toolchain for circt-abc-ip-lib (flow/formal.py).
#
# Everything comes from one pinned, checksummed release of YosysHQ's
# open-source OSS CAD Suite: Yosys, SymbiYosys (sby), yosys-smtbmc, ABC
# (pdr), Yices 2, Bitwuzla, Boolector, z3, EQY, Icarus Verilog, Verilator.
# Python 3 with PyYAML runs the library's flow scripts.
#
#   tools/formal/run.sh build             # build the image
#   tools/formal/run.sh sby -f tests/formal/smoke/smoke.sby
#
# To move to a newer suite, change OCS_DATE and OCS_SHA256 together
# (sha256 of oss-cad-suite-linux-x64-<YYYYMMDD>.tgz) and rerun the smoke test.
FROM ubuntu:24.04

ARG OCS_DATE=2026-09-01
ARG OCS_SHA256=5fb1556cae02df9a01ebbd7d8a07d689a6d1e2cb5513235c19187cf5d41f700b

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl python3 python3-yaml make git \
 && rm -rf /var/lib/apt/lists/*

RUN set -eu; d=$(echo "$OCS_DATE" | tr -d -); \
    curl -fsSL -o /tmp/ocs.tgz \
      "https://github.com/YosysHQ/oss-cad-suite-build/releases/download/${OCS_DATE}/oss-cad-suite-linux-x64-${d}.tgz"; \
    echo "${OCS_SHA256}  /tmp/ocs.tgz" | sha256sum -c -; \
    tar -xzf /tmp/ocs.tgz -C /opt; \
    rm /tmp/ocs.tgz

# The suite's bin/ wrappers set up their own library paths; putting them on
# PATH is all its environment script does for command-line use.
ENV PATH=/opt/oss-cad-suite/bin:$PATH \
    OCS_DATE=${OCS_DATE}

# The library's flow scripts look these up by environment variable.
ENV YOSYS=/opt/oss-cad-suite/bin/yosys \
    IVERILOG=/opt/oss-cad-suite/bin/iverilog

WORKDIR /work
CMD ["bash"]
