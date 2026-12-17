#!/usr/bin/env bash
# project-docs-dir.sh: resolve the project docs folder inside the project repo.
#
# Docs are ordinary files in one folder of the project repository (default: docs/).
# The folder name is stored per clone in git config (project-docs.dir), so it is
# never committed. The docs follow the project's own branches and commits.
#
# This script never runs git commit, push, or fetch, and never creates a folder
# unless --write or --set-dir is passed.
#
# Usage:
#   project-docs-dir.sh [--project <dir>]           Resolve only (writes nothing)
#   project-docs-dir.sh [--project <dir>] --read    Same as above, for reading
#   project-docs-dir.sh [--project <dir>] --write   Create the folder (configured only)
#   project-docs-dir.sh [--project <dir>] --set-dir <path>
#                                                   Store the folder name, then create it
#
# Stdout is key=value lines:
#   mode          configured | unnamed | name-taken | not-git
#   project_root  absolute path of the repository root
#   docs_name     folder relative to project_root (default: docs)
#   docs_dir      absolute folder path (only when mode=configured)
#   docs_exists   yes | no
#
#   unnamed     No folder is configured and docs/ does not exist. Ask the user
#               whether to use docs/. If not, ask for another folder.
#   name-taken  No folder is configured and docs/ exists but has no project-docs
#               marker (see has_marker). Ask whether to use another name or adopt docs/.
#   configured  Folder is known: from git config, or docs/ has a project-docs
#               marker. Read or write inside docs_dir.
#
# Exit codes: 0 ok, 1 usage or git error, 2 --write before a folder was agreed.

set -euo pipefail

DEFAULT_NAME="docs"
MODE=""
PROJECT="."
SET_DIR=""

usage() {
    cat <<'EOF'
usage: project-docs-dir.sh [--project <dir>] [--read|--write]
       project-docs-dir.sh [--project <dir>] --set-dir <path>
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --read|--write)
            if [ -n "$MODE" ]; then
                echo "Pass only one of --read, --write, or --set-dir." >&2
                exit 1
            fi
            MODE="${1#--}"
            ;;
        --set-dir)
            if [ -n "$MODE" ]; then
                echo "Pass only one of --read, --write, or --set-dir." >&2
                exit 1
            fi
            MODE="set-dir"
            shift
            SET_DIR="${1:-}"
            if [ -z "$SET_DIR" ]; then
                echo "--set-dir needs a folder path (relative to the repo, or absolute)." >&2
                exit 1
            fi
            ;;
        --project)
            shift
            PROJECT="${1:-}"
            if [ -z "$PROJECT" ]; then
                echo "--project needs a directory." >&2
                exit 1
            fi
            ;;
        --project=*)
            PROJECT="${1#--project=}"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

emit() {
    printf '%s=%s\n' "$1" "$2"
}

# A folder is "ours" when either marker is found anywhere in it (unit files such
# as units/<x>/FEATURE.md count too):
#   - any .md file has an updated-by line naming /project-docs, or
#   - a standard docs file (PRODUCT, STRUCTURE, TECH, MEMORIES, TECH_DEBT,
#     FEATURE) has ownership: agent-owned, co-owned, or human-owned.
# Other commands often rewrite updated-by later; the ownership line stays.
# Both checks ignore find's exit status, so pipefail cannot hide a match.
has_marker() {
    local dir="$1"
    [ -d "$dir" ] || return 1
    [ -n "$(find "$dir" -name .git -prune -o -type f -name '*.md' -exec grep -l -m1 '^updated-by: .*project-docs' {} + 2>/dev/null)" ] && return 0
    [ -n "$(find "$dir" -name .git -prune -o -type f \( -name PRODUCT.md -o -name STRUCTURE.md -o -name TECH.md -o -name MEMORIES.md -o -name TECH_DEBT.md -o -name FEATURE.md \) \
        -exec grep -l -E '^ownership: *(agent|co|human)-owned[[:space:]]*(#.*)?$' {} + 2>/dev/null)" ]
}

# Accepts a relative path (inside the repo) or an absolute / ~ path (anywhere).
validate_name() {
    local name="$1"
    case "$name" in
        "" | -* | .git | .git/* | */.git | */.git/*)
            echo "Invalid folder name: '$name'. Use a relative path such as docs, or an absolute path such as ~/Docs/my-app." >&2
            exit 1
            ;;
    esac
    case "/$name/" in
        */../*)
            echo "Invalid folder name: '$name'. '..' is not allowed." >&2
            exit 1
            ;;
    esac
}

ROOT="$(git -C "$PROJECT" rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$ROOT" ]; then
    emit mode not-git
    emit project_root "$PROJECT"
    echo "Not inside a git repository. Project docs need a git checkout." >&2
    exit 0
fi

if [ "$MODE" = "set-dir" ]; then
    NAME="${SET_DIR%/}"
    case "$NAME" in
        "~") NAME="$HOME" ;;
        "~/"*) NAME="$HOME/${NAME#"~/"}" ;;
    esac
    validate_name "$NAME"
    case "$NAME" in
        /*) SET_TARGET="$NAME" ;;
        *) SET_TARGET="$ROOT/$NAME" ;;
    esac
    git -C "$ROOT" config --local project-docs.dir "$NAME"
    mkdir -p "$SET_TARGET"
    echo "Stored project-docs.dir=$NAME in this clone's .git/config (not committed)." >&2
else
    NAME="$(git -C "$ROOT" config --local --get project-docs.dir 2>/dev/null || true)"
fi

if [ -n "$NAME" ]; then
    MODE_OUT="configured"
else
    if has_marker "$ROOT/$DEFAULT_NAME"; then
        # Written by an earlier run on another clone; no config needed.
        NAME="$DEFAULT_NAME"
        MODE_OUT="configured"
    elif [ -e "$ROOT/$DEFAULT_NAME" ]; then
        NAME="$DEFAULT_NAME"
        MODE_OUT="name-taken"
    else
        NAME="$DEFAULT_NAME"
        MODE_OUT="unnamed"
    fi
fi

case "$NAME" in
    /*) DIR="$NAME" ;;
    *) DIR="$ROOT/$NAME" ;;
esac
EXISTS="no"
[ -d "$DIR" ] && EXISTS="yes"

if [ "$MODE" = "write" ]; then
    if [ "$MODE_OUT" != "configured" ]; then
        echo "No docs folder agreed yet (mode=$MODE_OUT). Ask the user, then run --set-dir <name>." >&2
        exit 2
    fi
    mkdir -p "$DIR"
    EXISTS="yes"
fi

emit mode "$MODE_OUT"
emit project_root "$ROOT"
emit docs_name "$NAME"
if [ "$MODE_OUT" = "configured" ]; then
    emit docs_dir "$DIR"
fi
emit docs_exists "$EXISTS"
