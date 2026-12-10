#!/usr/bin/env bash
set -euo pipefail

# Wrapper around project-docs-dir.sh so workflow-principal skills and scripts
# have a stable repo-root entrypoint.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="$SCRIPT_DIR/../skills/engineering/project-docs/scripts/project-docs-dir.sh"

if [ ! -f "$TARGET" ]; then
    echo "ERROR: project-docs-dir.sh not found at $TARGET" >&2
    exit 1
fi

exec bash "$TARGET" "$@"
