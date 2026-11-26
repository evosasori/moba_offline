#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="${ROOT_DIR}/shared/data"
DST_DIR="${ROOT_DIR}/client/data"

mkdir -p "${DST_DIR}"
cp "${SRC_DIR}"/*.json "${DST_DIR}/"

python3 -c '
import glob, json, sys
for path in sorted(glob.glob(sys.argv[1] + "/*.json") + glob.glob(sys.argv[2] + "/*.json")):
    with open(path, "r", encoding="utf-8") as f:
        json.load(f)
print("Synced and validated JSON catalogs in", sys.argv[2])
' "${SRC_DIR}" "${DST_DIR}"
