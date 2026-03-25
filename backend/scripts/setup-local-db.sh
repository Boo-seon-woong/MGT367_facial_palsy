#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

DEFAULT_DB_PATH="${ROOT_DIR}/data/face_rehab.sqlite3"
DB_PATH="${DATABASE_PATH:-}"

if [[ -z "${DB_PATH}" && -f "${ROOT_DIR}/.env" ]]; then
  DB_PATH="$(grep -E '^DATABASE_PATH=' "${ROOT_DIR}/.env" | head -n 1 | cut -d '=' -f2-)"
fi

DB_PATH="${DB_PATH:-$DEFAULT_DB_PATH}"

if [[ "${DB_PATH}" != /* ]]; then
  DB_PATH="${ROOT_DIR}/${DB_PATH#./}"
fi

DB_DIR="$(dirname "${DB_PATH}")"
mkdir -p "${DB_DIR}"

if [[ ! -f "${DB_PATH}" ]]; then
  touch "${DB_PATH}"
fi

echo "[INFO] SQLite file ready: ${DB_PATH}"
