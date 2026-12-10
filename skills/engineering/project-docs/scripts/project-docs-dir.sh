#!/usr/bin/env bash
# project-docs-dir.sh: locate (and, when asked, create) the external docs checkout
# for the project in front of you.
#
# One docs git repo per project, under a per-machine folder (<docs-root>).
# The docs branch name equals the project branch. Each branch is checked out
# as its own worktree, so this script never switches branches.
#
# <docs-root> comes from $PROJECT_DOCS_ROOT, else the first line of
# ${XDG_CONFIG_HOME:-~/.config}/project-docs/docs-root.
#
# Stdout is key=value lines, except --check-ids (one "duplicate ..." line per
# repeated id) and --help. Progress from git goes to stderr. This script does
# not fetch, push, or commit, except the single attributes commit made by --init.
#
# Usage:
#   project-docs-dir.sh [--project <dir>]
#   project-docs-dir.sh [--project <dir>] --read
#   project-docs-dir.sh [--project <dir>] --write
#   project-docs-dir.sh [--project <dir>] --init
#   project-docs-dir.sh --set-root <dir>
#   project-docs-dir.sh --check-ids <dir>
#
#   (no mode)  Resolve only. Prints where docs are. Writes nothing.
#   --read     Check out a worktree when that branch already exists (locally
#              or as origin/<branch>). If the project branch has no docs yet,
#              check out the default branch instead.
#   --write    Create the project branch from the default docs branch when it
#              is missing, then check out its worktree. If the docs repo does
#              not exist, print state=no-repo and create nothing.
#   --init     Create the docs repo and the default branch. The first commit
#              contains only .gitattributes. Asks for nothing; the caller must
#              already have consent. Requires git >= 2.42.
#   --set-root <dir>
#              Configure <docs-root> on this machine (creates <dir> if needed
#              and writes ${XDG_CONFIG_HOME:-~/.config}/project-docs/docs-root).
#   --check-ids <dir>
#              List M- / TD- ids that occur more than once in a single
#              MEMORIES.md or TECH_DEBT.md. Exit 1 when any duplicate exists.

set -euo pipefail

MODE=""
PROJECT=""
CHECK_DIR=""
SET_ROOT_DIR=""

usage() {
    cat <<'EOF'
usage: project-docs-dir.sh [--project <dir>] [--read|--write|--init]
       project-docs-dir.sh --set-root <dir>
       project-docs-dir.sh --check-ids <dir>
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --read|--write|--init)
            if [ -n "$MODE" ]; then
                echo "Pass only one of --read, --write, --init, --set-root, or --check-ids." >&2
                exit 1
            fi
            MODE="${1#--}"
            ;;
        --set-root)
            if [ -n "$MODE" ]; then
                echo "Pass only one of --read, --write, --init, --set-root, or --check-ids." >&2
                exit 1
            fi
            MODE="set-root"
            shift
            SET_ROOT_DIR="${1:-}"
            if [ -z "$SET_ROOT_DIR" ]; then
                echo "--set-root needs a directory." >&2
                exit 1
            fi
            ;;
        --check-ids)
            if [ -n "$MODE" ]; then
                echo "Pass only one of --read, --write, --init, --set-root, or --check-ids." >&2
                exit 1
            fi
            MODE="check-ids"
            shift
            CHECK_DIR="${1:-}"
            if [ -z "$CHECK_DIR" ]; then
                echo "--check-ids needs a directory." >&2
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

# Lexical cleanup of an absolute path. The path does not have to exist.
normalize_path() {
    local input="$1"
    local part result=""
    local IFS=/
    for part in $input; do
        case "$part" in
            ""|".")
                ;;
            "..")
                case "$result" in
                    ""|"/")
                        result="/"
                        ;;
                    *)
                        result="${result%/*}"
                        [ -n "$result" ] || result="/"
                        ;;
                esac
                ;;
            *)
                if [ "$result" = "/" ] || [ -z "$result" ]; then
                    result="/$part"
                else
                    result="$result/$part"
                fi
                ;;
        esac
    done
    [ -n "$result" ] || result="/"
    printf '%s\n' "$result"
}

expand_user_path() {
    local p="$1"
    case "$p" in
        "~")
            p="$HOME"
            ;;
        "~/"*)
            p="$HOME/${p#~/}"
            ;;
    esac
    case "$p" in
        /*)
            ;;
        *)
            p="$(pwd)/$p"
            ;;
    esac
    normalize_path "$p"
}

# Physical path. Existing directories go through pwd -P so /tmp and /var match
# the paths git records for worktrees.
canon_path() {
    local p
    p="$(normalize_path "$1")"
    if [ -d "$p" ]; then
        (cd "$p" && pwd -P)
        return
    fi
    local parent base
    parent="$(dirname "$p")"
    base="$(basename "$p")"
    if [ -d "$parent" ]; then
        printf '%s/%s\n' "$(cd "$parent" && pwd -P)" "$base"
    else
        printf '%s\n' "$p"
    fi
}

config_file() {
    printf '%s/project-docs/docs-root\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

set_docs_root() {
    local expanded target file
    expanded="$(expand_user_path "$SET_ROOT_DIR")"
    mkdir -p "$expanded"
    target="$(canon_path "$expanded")"
    file="$(config_file)"
    mkdir -p "$(dirname "$file")"
    if [ -f "$file" ] && [ "$(sed -n '1p' "$file" | tr -d '\r')" = "$target" ]; then
        emit mode configured
        emit docs_root "$target"
        emit config_file "$file"
        return 0
    fi
    printf '%s\n' "$target" > "$file"
    emit mode configured
    emit docs_root "$target"
    emit config_file "$file"
}

# Sets ROOT_MODE (unconfigured|missing|ok) and DOCS_ROOT. Not called from $().
resolve_docs_root() {
    local raw=""
    DOCS_ROOT=""
    ROOT_MODE="unconfigured"
    if [ -n "${PROJECT_DOCS_ROOT:-}" ]; then
        raw="$PROJECT_DOCS_ROOT"
    else
        local file
        file="$(config_file)"
        if [ -f "$file" ]; then
            raw="$(sed -n '1p' "$file" | tr -d '\r')"
            raw="$(printf '%s' "$raw" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        fi
    fi
    if [ -z "$raw" ]; then
        ROOT_MODE="unconfigured"
        return
    fi
    DOCS_ROOT="$(canon_path "$(expand_user_path "$raw")")"
    if [ ! -d "$DOCS_ROOT" ]; then
        ROOT_MODE="missing"
        return
    fi
    ROOT_MODE="ok"
}

git_at_least_242() {
    local ver major minor
    ver="$(git --version | sed -n 's/git version \([0-9][0-9]*\.[0-9][0-9]*\).*/\1/p')"
    major="${ver%%.*}"
    minor="${ver#*.}"
    minor="${minor%%.*}"
    if [ -z "$major" ] || [ -z "$minor" ]; then
        echo "Could not read the git version." >&2
        return 1
    fi
    if [ "$major" -lt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -lt 42 ]; }; then
        echo "git >= 2.42 is required for --init (found $(git --version))." >&2
        return 1
    fi
}

# Branch names become a single path segment: feature/TJA-2209 -> feature--TJA-2209.
branch_dir_name() {
    printf '%s\n' "$1" | sed 's#/#--#g'
}

valid_branch_name() {
    local branch="$1"
    local dir
    case "$branch" in
        ""|*..*|-*|*/-*|*//*|*' '*|*'	'*)
            return 1
            ;;
    esac
    dir="$(branch_dir_name "$branch")"
    case "$dir" in
        ""|.|..|.bare|.git)
            return 1
            ;;
    esac
    return 0
}

valid_project_key() {
    local key="$1"
    local part
    case "$key" in
        ""|/*|..|.)
            return 1
            ;;
    esac
    local IFS=/
    for part in $key; do
        case "$part" in
            ""|.|..|.bare|.git)
                return 1
                ;;
        esac
    done
    return 0
}

# Fills PROJ_MODE plus PROJECT_ABS, PROJECT_BRANCH, PROJECT_KEY, DEFAULT_BRANCH.
# Not called from $(). On failure the globals may be partial.
resolve_project() {
    local start
    PROJECT_ABS=""
    PROJECT_BRANCH=""
    PROJECT_KEY=""
    DEFAULT_BRANCH=""
    PROJ_MODE="not-git"
    if [ -n "$PROJECT" ]; then
        start="$PROJECT"
    else
        start="."
    fi
    if [ ! -d "$start" ]; then
        echo "Project directory does not exist: $start" >&2
        PROJ_MODE="not-git"
        return
    fi
    PROJECT_ABS="$(cd "$start" && pwd -P)"
    if ! git -C "$PROJECT_ABS" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        PROJ_MODE="not-git"
        return
    fi
    if ! PROJECT_BRANCH="$(git -C "$PROJECT_ABS" symbolic-ref --short HEAD 2>/dev/null)"; then
        PROJ_MODE="detached"
        return
    fi
    if ! valid_branch_name "$PROJECT_BRANCH"; then
        echo "Unsupported project branch name: $PROJECT_BRANCH" >&2
        PROJ_MODE="bad-branch"
        return
    fi

    local override="" toplevel common main_name rel
    override="$(git -C "$PROJECT_ABS" config --get project-docs.key 2>/dev/null || true)"
    # Relative rev-parse paths are relative to the project directory (git -C),
    # not to the repo toplevel. A subdirectory would be wrong if joined to toplevel.
    if ! toplevel="$(git -C "$PROJECT_ABS" rev-parse --path-format=absolute --show-toplevel 2>/dev/null)"; then
        toplevel="$(git -C "$PROJECT_ABS" rev-parse --show-toplevel)"
    fi
    toplevel="$(cd "$toplevel" && pwd -P)"
    if ! common="$(git -C "$PROJECT_ABS" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"; then
        common="$(git -C "$PROJECT_ABS" rev-parse --git-common-dir)"
        case "$common" in
            /*)
                ;;
            *)
                common="$PROJECT_ABS/$common"
                ;;
        esac
    fi
    common="$(canon_path "$common")"
    main_name="$(basename "$(dirname "$common")")"

    rel=""
    case "$PROJECT_ABS" in
        "$toplevel")
            ;;
        "$toplevel"/*)
            rel="${PROJECT_ABS#"$toplevel"/}"
            ;;
        *)
            echo "Project path is outside its git worktree: $PROJECT_ABS" >&2
            PROJ_MODE="not-git"
            return
            ;;
    esac

    if [ -n "$override" ]; then
        PROJECT_KEY="$override"
    elif [ -n "$rel" ]; then
        PROJECT_KEY="$main_name/$rel"
    else
        PROJECT_KEY="$main_name"
    fi
    if ! valid_project_key "$PROJECT_KEY"; then
        echo "Unsupported project key: $PROJECT_KEY" >&2
        PROJ_MODE="bad-key"
        return
    fi

    local origin_head
    origin_head="$(git -C "$PROJECT_ABS" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)"
    if [ -n "$origin_head" ]; then
        DEFAULT_BRANCH="${origin_head#origin/}"
    fi
    PROJ_MODE="ok"
}

docs_git() {
    git --git-dir="$DOCS_REPO/.bare" "$@"
}

repo_exists() {
    [ -n "${DOCS_REPO:-}" ] && [ -d "$DOCS_REPO/.bare" ] && docs_git rev-parse --git-dir >/dev/null 2>&1
}

branch_ref_exists() {
    local branch="$1"
    repo_exists || return 1
    docs_git show-ref --verify --quiet "refs/heads/$branch" \
        || docs_git show-ref --verify --quiet "refs/remotes/origin/$branch"
}

local_branch_exists() {
    local branch="$1"
    repo_exists || return 1
    docs_git show-ref --verify --quiet "refs/heads/$branch"
}

worktree_path_for() {
    local branch="$1"
    repo_exists || return 0
    docs_git worktree list --porcelain | awk -v branch="refs/heads/$branch" '
        /^worktree / { path = substr($0, 10); next }
        /^branch / { if ($2 == branch) { print path; exit } }
    '
}

expected_worktree() {
    local branch="$1"
    printf '%s/%s\n' "$DOCS_REPO" "$(branch_dir_name "$branch")"
}

# Echo the worktree path. Creates the local branch from origin/<branch> when
# that remote-tracking ref is already present. Does not fetch.
ensure_worktree() {
    local branch="$1"
    local existing dest
    existing="$(worktree_path_for "$branch" || true)"
    if [ -n "$existing" ]; then
        if [ -d "$existing" ]; then
            canon_path "$existing"
            return 0
        fi
        docs_git worktree prune >&2
    fi
    if ! local_branch_exists "$branch"; then
        if docs_git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
            docs_git branch --no-track "$branch" "refs/remotes/origin/$branch" >&2
        else
            echo "Docs branch does not exist: $branch" >&2
            return 1
        fi
    fi
    dest="$(expected_worktree "$branch")"
    if [ -e "$dest" ]; then
        echo "Cannot check out $branch; path already exists: $dest" >&2
        return 1
    fi
    mkdir -p "$(dirname "$dest")"
    docs_git worktree add "$dest" "$branch" >&2
    canon_path "$dest"
}

emit_external() {
    emit mode external
    emit docs_root "$DOCS_ROOT"
    emit project_key "$PROJECT_KEY"
    emit docs_repo "$DOCS_REPO"
    emit project_branch "$PROJECT_BRANCH"
    emit default_branch "$DEFAULT_BRANCH"
    emit docs_branch "$PROJECT_BRANCH"
    emit state "$STATE"
    emit docs_dir "$DOCS_DIR"
    emit reading_from "$READING_FROM"
    emit worktree_path "$WORKTREE_PATH"
}

# Fill STATE, DOCS_DIR, READING_FROM, WORKTREE_PATH from what is already on disk.
describe_state() {
    STATE=""
    DOCS_DIR=""
    READING_FROM=""
    WORKTREE_PATH=""
    DOCS_REPO="$(canon_path "$DOCS_ROOT/$PROJECT_KEY")"
    if [ -n "$PROJECT_BRANCH" ]; then
        WORKTREE_PATH="$(expected_worktree "$PROJECT_BRANCH")"
    fi
    if ! repo_exists; then
        STATE="no-repo"
        return
    fi
    if [ -z "$DEFAULT_BRANCH" ]; then
        STATE="no-default"
        return
    fi
    if ! valid_branch_name "$DEFAULT_BRANCH"; then
        echo "Unsupported default branch name: $DEFAULT_BRANCH" >&2
        STATE="no-default"
        return
    fi
    local current_wt="" default_wt=""
    if branch_ref_exists "$PROJECT_BRANCH"; then
        current_wt="$(worktree_path_for "$PROJECT_BRANCH" || true)"
        if [ -n "$current_wt" ] && [ -d "$current_wt" ]; then
            STATE="ready"
            DOCS_DIR="$(canon_path "$current_wt")"
            READING_FROM="$PROJECT_BRANCH"
            return
        fi
        STATE="no-worktree"
        return
    fi
    if branch_ref_exists "$DEFAULT_BRANCH"; then
        default_wt="$(worktree_path_for "$DEFAULT_BRANCH" || true)"
        STATE="new-branch"
        READING_FROM="$DEFAULT_BRANCH"
        if [ -n "$default_wt" ] && [ -d "$default_wt" ]; then
            DOCS_DIR="$(canon_path "$default_wt")"
        fi
        return
    fi
    STATE="missing-default"
}

attributes_file() {
    printf '%s\n' \
        "MEMORIES.md merge=union" \
        "TECH_DEBT.md merge=union"
}

init_repo() {
    git_at_least_242
    if [ -z "$DEFAULT_BRANCH" ]; then
        echo "No origin/HEAD on the project. Set it with: git remote set-head origin <branch>" >&2
        exit 1
    fi
    if ! valid_branch_name "$DEFAULT_BRANCH"; then
        echo "Unsupported default branch name: $DEFAULT_BRANCH" >&2
        exit 1
    fi
    DOCS_REPO="$(canon_path "$DOCS_ROOT/$PROJECT_KEY")"
    if repo_exists; then
        if ! branch_ref_exists "$DEFAULT_BRANCH"; then
            local wt
            wt="$(expected_worktree "$DEFAULT_BRANCH")"
            if [ -e "$wt" ]; then
                echo "Cannot create $DEFAULT_BRANCH; path already exists: $wt" >&2
                exit 1
            fi
            mkdir -p "$(dirname "$wt")"
            docs_git worktree add --orphan -b "$DEFAULT_BRANCH" "$wt" >&2
            attributes_file > "$wt/.gitattributes"
            git -C "$wt" add .gitattributes >&2
            if ! git -C "$wt" commit -m "docs: initial attributes" >&2; then
                echo "The initial commit needs git user.name and user.email." >&2
                exit 1
            fi
            STATE="initialized"
            DOCS_DIR="$(canon_path "$wt")"
            READING_FROM="$DEFAULT_BRANCH"
            WORKTREE_PATH="$(expected_worktree "$PROJECT_BRANCH")"
            emit_external
            return
        fi
        DOCS_DIR="$(ensure_worktree "$DEFAULT_BRANCH")"
        STATE="exists"
        READING_FROM="$DEFAULT_BRANCH"
        WORKTREE_PATH="$(expected_worktree "$PROJECT_BRANCH")"
        emit_external
        return
    fi
    if [ -e "$DOCS_REPO" ] && [ -n "$(ls -A "$DOCS_REPO" 2>/dev/null || true)" ]; then
        echo "Refusing to init: $DOCS_REPO exists and is not a docs repo." >&2
        exit 1
    fi
    mkdir -p "$DOCS_REPO"
    git init --bare "$DOCS_REPO/.bare" >&2
    printf 'gitdir: ./.bare\n' > "$DOCS_REPO/.git"
    local wt
    wt="$(expected_worktree "$DEFAULT_BRANCH")"
    docs_git worktree add --orphan -b "$DEFAULT_BRANCH" "$wt" >&2
    attributes_file > "$wt/.gitattributes"
    git -C "$wt" add .gitattributes >&2
    if ! git -C "$wt" commit -m "docs: initial attributes" >&2; then
        echo "The initial commit needs git user.name and user.email." >&2
        exit 1
    fi
    STATE="initialized"
    DOCS_DIR="$(canon_path "$wt")"
    READING_FROM="$DEFAULT_BRANCH"
    WORKTREE_PATH="$(expected_worktree "$PROJECT_BRANCH")"
    emit_external
}

write_branch() {
    DOCS_REPO="$(canon_path "$DOCS_ROOT/$PROJECT_KEY")"
    WORKTREE_PATH="$(expected_worktree "$PROJECT_BRANCH")"
    if ! repo_exists; then
        STATE="no-repo"
        DOCS_DIR=""
        READING_FROM=""
        emit_external
        return
    fi
    if [ -z "$DEFAULT_BRANCH" ] || ! valid_branch_name "$DEFAULT_BRANCH"; then
        echo "No usable origin/HEAD on the project. Set it with: git remote set-head origin <branch>" >&2
        exit 1
    fi
    if ! branch_ref_exists "$DEFAULT_BRANCH"; then
        echo "Default docs branch '$DEFAULT_BRANCH' does not exist. Run --init after the user agrees." >&2
        exit 1
    fi
    if ! local_branch_exists "$PROJECT_BRANCH"; then
        if docs_git show-ref --verify --quiet "refs/remotes/origin/$PROJECT_BRANCH"; then
            docs_git branch --no-track "$PROJECT_BRANCH" "refs/remotes/origin/$PROJECT_BRANCH" >&2
        else
            docs_git branch --no-track "$PROJECT_BRANCH" "$DEFAULT_BRANCH" >&2
        fi
        STATE="created"
    else
        STATE="ready"
    fi
    DOCS_DIR="$(ensure_worktree "$PROJECT_BRANCH")"
    READING_FROM="$PROJECT_BRANCH"
    emit_external
}

read_branch() {
    describe_state
    if [ "$STATE" = "no-repo" ] || [ "$STATE" = "no-default" ] || [ "$STATE" = "missing-default" ]; then
        emit_external
        return
    fi
    if [ "$STATE" = "ready" ] || [ "$STATE" = "no-worktree" ]; then
        DOCS_DIR="$(ensure_worktree "$PROJECT_BRANCH")"
        STATE="ready"
        READING_FROM="$PROJECT_BRANCH"
        emit_external
        return
    fi
    # new-branch: read the default branch, do not create the project branch.
    if ! branch_ref_exists "$DEFAULT_BRANCH"; then
        STATE="missing-default"
        DOCS_DIR=""
        READING_FROM=""
        emit_external
        return
    fi
    DOCS_DIR="$(ensure_worktree "$DEFAULT_BRANCH")"
    STATE="new-branch"
    READING_FROM="$DEFAULT_BRANCH"
    emit_external
}

check_ids() {
    local dir
    if [ ! -d "$CHECK_DIR" ]; then
        echo "--check-ids directory does not exist: $CHECK_DIR" >&2
        exit 1
    fi
    dir="$(canon_path "$CHECK_DIR")"
    local found=0
    local file
    # bash 3.2 has no mapfile. Newlines in paths are not supported.
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        local dups
        dups="$(awk -F'|' '
            function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
            {
                id = trim($2)
                if (id ~ /^(M-[0-9]+|TD-[0-9]+)$/) count[id]++
            }
            END {
                for (id in count) if (count[id] > 1) print id, count[id]
            }
        ' "$file")"
        if [ -n "$dups" ]; then
            local rel="${file#"$dir"/}"
            local line id count
            while IFS= read -r line; do
                [ -n "$line" ] || continue
                id="${line%% *}"
                count="${line#* }"
                printf 'duplicate %s %s %s\n' "$id" "$count" "$rel"
                found=1
            done <<EOF
$dups
EOF
        fi
    done <<EOF
$(find "$dir" \( -name .git -o -name .bare \) -prune -o -type f \( -name 'MEMORIES.md' -o -name 'TECH_DEBT.md' \) -print)
EOF
    if [ "$found" -ne 0 ]; then
        exit 1
    fi
}

if [ "$MODE" = "set-root" ]; then
    set_docs_root
    exit 0
fi

if [ "$MODE" = "check-ids" ]; then
    check_ids
    exit 0
fi

resolve_docs_root
if [ "$ROOT_MODE" = "unconfigured" ]; then
    emit mode unconfigured
    exit 0
fi
if [ "$ROOT_MODE" = "missing" ]; then
    emit mode missing
    emit docs_root "$DOCS_ROOT"
    exit 0
fi

resolve_project
case "$PROJ_MODE" in
    not-git)
        emit mode not-git
        if [ -z "$MODE" ]; then
            exit 0
        fi
        exit 1
        ;;
    detached)
        emit mode detached
        emit docs_root "$DOCS_ROOT"
        emit project_key "${PROJECT_KEY:-}"
        if [ -z "$MODE" ]; then
            exit 0
        fi
        echo "The project is in detached HEAD. Docs are not read or written." >&2
        exit 2
        ;;
    bad-branch|bad-key)
        emit mode "$PROJ_MODE"
        exit 1
        ;;
esac

DOCS_REPO="$(canon_path "$DOCS_ROOT/$PROJECT_KEY")"

case "$MODE" in
    "")
        describe_state
        emit_external
        ;;
    read)
        read_branch
        ;;
    write)
        write_branch
        ;;
    init)
        init_repo
        ;;
    *)
        echo "Unknown mode: $MODE" >&2
        exit 1
        ;;
esac
