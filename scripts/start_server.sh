#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${ROOT_DIR}/build/moba-server"

mkdir -p "${ROOT_DIR}/build" "${ROOT_DIR}/server/data"

echo "Building Go local server..."
(cd "${ROOT_DIR}/server" && go build -o "${BIN}" ./cmd/server)

echo "Starting MOBA Offline local server on http://127.0.0.1:8080 ..."
exec "${BIN}" \
  --addr "127.0.0.1:8080" \
  --db "${ROOT_DIR}/server/data/moba_offline.db" \
  --catalog "${ROOT_DIR}/shared/data"
