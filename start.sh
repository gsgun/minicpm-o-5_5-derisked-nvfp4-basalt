#!/usr/bin/env bash
# MiniCPM-o-5.5 DERISKED NVFP4 Basalt — rtx candidate serve line.
# Mirrors the production bench serve line verbatim. --python is LAST.
# Defaults are the measured co-residency-safe configuration; override via env.
set -euo pipefail

PACK="${PACK:-/root/models/minicpm-o-5_5-derisked-basalt/MiniCPM-o-5_5-DERISKED-NVFP4.basalt}"
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8012}"
BASALT_PYTHON="${BASALT_PYTHON:-/root/basalt-src/.venv/bin/python}"

# Refuse to serve a pack whose hash does not match the published fingerprint.
if ! echo "8d38a4a352051b7f744d9663fe49c0c9486793998cce7609e40ea87ec486f022  ${PACK}" | sha256sum -c - >/dev/null 2>&1; then
  echo "start.sh: pack hash mismatch or pack missing: ${PACK}" >&2
  exit 1
fi

exec basalt serve "${PACK}" \
  --host "${HOST}" --port "${PORT}" \
  --kv int8 --max-context 32768 --max-running 2 --spec 0 --suffix-draft 0 \
  --vram-reserve-mib 12288 --ram-reserve-mib 6144 \
  --python "${BASALT_PYTHON}"
