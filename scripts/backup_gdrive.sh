#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT_ARCHIVE="/tmp/moba_offline_backup_${STAMP}.tar.gz"

echo "Creating clean backup archive (excluding .godot/, build/, and sqlite WAL files)..."
tar -czf "${OUT_ARCHIVE}" \
  --exclude='.godot' \
  --exclude='build' \
  --exclude='*.db-wal' \
  --exclude='*.db-shm' \
  -C "$(dirname "${ROOT_DIR}")" \
  "$(basename "${ROOT_DIR}")"

echo "Archive ready at: ${OUT_ARCHIVE}"
if [ "${1:-}" = "--upload" ]; then
  if command -v gdrive >/dev/null 2>&1; then
    if [ -n "${2:-}" ]; then
      gdrive mutate upload "${OUT_ARCHIVE}" --parent "$2"
    else
      gdrive mutate upload "${OUT_ARCHIVE}"
    fi
  else
    echo "gdrive CLI not found on PATH; skipping upload."
  fi
else
  echo "Run '$0 --upload [DRIVE_FOLDER_ID]' to upload this clean snapshot to Google Drive."
fi
