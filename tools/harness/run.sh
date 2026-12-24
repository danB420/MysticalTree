#!/usr/bin/env bash
# Runs every spec headless (no Roblox Studio). Exit code 1 on any failure.
#   tools/harness/run.sh                 everything
#   tools/harness/run.sh seeds "wallet"  only files or cases whose name contains one of the words
#   HARNESS_VERBOSE=1 ...                every case with its time
#   HARNESS_WORKERS=1 ...                spec files at the same time (default 4)
#   HARNESS_SEED=7 ...                   other dice (runs are repeatable; the default seed is fixed)
# Needs lune (pinned in rokit.toml): `rokit install`, or put a `lune` binary on PATH / in $LUNE.
set -euo pipefail
cd "$(dirname "$0")/../.."
LUNE="${LUNE:-$(command -v lune || true)}"
if [ -z "$LUNE" ] && [ -x /opt/tools/lune/lune ]; then LUNE=/opt/tools/lune/lune; fi
if [ -z "$LUNE" ]; then
	echo "lune not found: run 'rokit install' (https://github.com/rojo-rbx/rokit)" >&2
	exit 2
fi
export LUNE
exec timeout "${HARNESS_TIMEOUT:-180}" "$LUNE" run tools/harness/run.luau "$@"
