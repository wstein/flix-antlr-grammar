#!/usr/bin/env bash
set -euo pipefail
umask 022
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "$REPO/scripts/flix-spec-conformance-081.py" "$@"
