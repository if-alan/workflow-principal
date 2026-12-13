#!/bin/bash
# Install the Principal Workflow Engineer toolkit (workflow-principal) for
# Claude Code, Cursor, OpenCode, Antigravity, Codex, Gemini CLI, and Claude Desktop upload zips.
# Usage: bash install-workflow-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|all] [--docs-root <path>]
# Idempotent: safe to run multiple times.

set -e

TARGET="all"
DOCS_ROOT_ARG=""

while [ $# -gt 0 ]; do
    case "$1" in
        --target=*) TARGET="${1#*=}" ;;
        --target)
            shift
            [ -n "${1:-}" ] || { echo "--target requires a value" >&2; exit 1; }
            TARGET="$1"
            ;;
        --docs-root=*) DOCS_ROOT_ARG="${1#*=}" ;;
        --docs-root)
            shift
            DOCS_ROOT_ARG="${1:-}"
            [ -n "$DOCS_ROOT_ARG" ] || { echo "--docs-root requires a path" >&2; exit 1; }
            ;;
        -h|--help)
            echo "Usage: bash install-workflow-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|all] [--docs-root <path>]"
            exit 0
            ;;
        *)
            echo "Unknown option: $1 (use --target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|all and optional --docs-root <path>)" >&2
            exit 1
            ;;
    esac
    shift
done

validate_target() {
    local item
    IFS=',' read -ra _targets <<< "$TARGET"
    for item in "${_targets[@]}"; do
        case "$item" in
            claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|all) ;;
            *) echo "Invalid --target '$TARGET' (use claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|all)" >&2; exit 1 ;;
        esac
    done
}
validate_target

has_target() {
    local needle="$1"
    local item
    IFS=',' read -ra _tlist <<< "$TARGET"
    for item in "${_tlist[@]}"; do
        if [ "$item" = "all" ] || [ "$item" = "$needle" ]; then
            return 0
        fi
    done
    return 1
}

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

CLAUDE_SKILLS_DIR="$HOME/.claude/skills"
CLAUDE_DESKTOP_UPLOADS_DIR="$HOME/.claude-desktop-uploads"
CURSOR_SKILLS_DIR="$HOME/.cursor/skills"
AGENTS_SKILLS_DIR="$HOME/.agents/skills"
OPENCODE_SKILL_DIR="$HOME/.config/opencode/skill"
ANTIGRAVITY_PLUGIN_DIR="$HOME/.gemini/config/plugins/workflow-principal"
ANTIGRAVITY_SKILLS_DIR="$ANTIGRAVITY_PLUGIN_DIR/skills"
CODEX_PROMPTS_DIR="$HOME/.codex/prompts"
GEMINI_COMMANDS_DIR="$HOME/.gemini/commands"

require_jq_warn() {
    if ! command -v jq >/dev/null 2>&1; then
        echo ""
        echo "WARNING: jq is not installed. Cannot auto-update $1."
        echo "Install jq (brew install jq / apt install jq) and re-run, or add the entry manually."
        return 1
    fi
    return 0
}

ensure_symlink() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local parent
    parent="$(dirname "$target")"
    mkdir -p "$parent"

    if [ -L "$target" ]; then
        local current
        current="$(readlink "$target")"
        if [ "$current" = "$source" ]; then
            echo "${pad}Already linked correctly, skipping."
            return 0
        fi
        echo "${pad}Replacing existing symlink ($current)."
        rm "$target"
    elif [ -e "$target" ]; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir -> $backup"
        mv "$target" "$backup"
    fi

    ln -s "$source" "$target"
    echo "${pad}Linked."
}

# Claude Desktop rejects a zip whose root is SKILL.md. The skill folder must be the
# top entry (<name>/SKILL.md). Skip rewrite when extracted files match.
# (Duplicated from skills/install-skills.sh on purpose — each folder stays self-contained.)
write_claude_desktop_skill_zip() {
    local name="$1"
    local source_dir="$2"
    local dest="$CLAUDE_DESKTOP_UPLOADS_DIR/$name.zip"
    local base
    base="$(basename "$source_dir")"
    if [ "$base" != "$name" ]; then
        echo "      ERROR: skill directory '$base' must be named '$name' (Claude requires the folder name to match SKILL.md)." >&2
        exit 1
    fi
    if ! command -v zip >/dev/null 2>&1; then
        echo "      WARNING: zip is missing. Zip the folder '$name' from its parent so the archive contains $name/SKILL.md."
        echo "      Source folder: $source_dir"
        return 0
    fi
    mkdir -p "$CLAUDE_DESKTOP_UPLOADS_DIR"
    local tmp="${dest}.tmp-${STAMP}"
    rm -f "$tmp"
    (
        cd "$(dirname "$source_dir")" || exit 1
        zip -qr -X "$tmp" "$name" -x '*.DS_Store' -x '*/.DS_Store' -x '__MACOSX/*' -x '*/__MACOSX/*'
    )
    if [ -f "$dest" ]; then
        local extracted
        extracted="$(mktemp -d "${TMPDIR:-/tmp}/claude-desktop-zip.XXXXXX")"
        if unzip -q "$dest" -d "$extracted" \
            && diff -rq -x '.DS_Store' -x '__MACOSX' "$source_dir" "$extracted/$name" >/dev/null 2>&1; then
            rm -rf "$extracted"
            rm -f "$tmp"
            echo "      Upload zip already matches, skipping → $dest"
            return 0
        fi
        rm -rf "$extracted"
    fi
    mv "$tmp" "$dest"
    echo "      Upload zip → $dest"
}

ensure_plugin_manifest() {
    local manifest="$ANTIGRAVITY_PLUGIN_DIR/plugin.json"
    mkdir -p "$ANTIGRAVITY_PLUGIN_DIR"
    local tmp="${manifest}.tmp-${STAMP}"
    cat > "$tmp" <<'EOF'
{
  "name": "workflow-principal",
  "displayName": "Principal Workflow Engineer",
  "version": "1.3.2",
  "description": "Principal software engineering and productivity workflow skills (including external project-docs).",
  "suggestedPrompts": [
    "Document this repository using /project-docs",
    "Run /grill-with-docs to sharpen this design",
    "Configure this repo with /setup-project",
    "Review changes with /code-review"
  ]
}
EOF
    if [ -f "$manifest" ] && cmp -s "$tmp" "$manifest"; then
        rm "$tmp"
    else
        mv "$tmp" "$manifest"
        echo "    Updated plugin manifest -> $manifest"
    fi
}

cleanup_stale_links() {
    local dirs=(
        "$CLAUDE_SKILLS_DIR"
        "$CURSOR_SKILLS_DIR"
        "$AGENTS_SKILLS_DIR"
        "$OPENCODE_SKILL_DIR"
        "$ANTIGRAVITY_SKILLS_DIR"
        "$HOME/.gemini/config/plugins/ai-kit/skills"
    )
    local dir link current
    for dir in "${dirs[@]}"; do
        [ -d "$dir" ] || continue
        for link in "$dir"/*; do
            [ -L "$link" ] || continue
            current="$(readlink "$link")"
            case "$current" in
                */skills/project-docs|*/agent/grill-me/*|*/ask-matt|*/setup-matt-pocock-skills)
                    if [ ! -e "$link" ] || [ "$(basename "$link")" = "project-docs" ] || [ "$(basename "$link")" = "ask-matt" ] || [ "$(basename "$link")" = "setup-matt-pocock-skills" ]; then
                        rm -f "$link"
                        echo "    Removed stale symlink: $link"
                    fi
                    ;;
            esac
        done
    done

    for link in "$CODEX_PROMPTS_DIR/ask-matt.md" "$CODEX_PROMPTS_DIR/setup-matt-pocock-skills.md"; do
        if [ -L "$link" ] || [ -f "$link" ]; then
            rm -f "$link"
            echo "    Removed stale Codex prompt: $link"
        fi
    done

    for link in "$GEMINI_COMMANDS_DIR/ask-matt.toml" "$GEMINI_COMMANDS_DIR/setup-matt-pocock-skills.toml"; do
        if [ -f "$link" ]; then
            rm -f "$link"
            echo "    Removed stale Gemini command: $link"
        fi
    done

    if [ -d "$HOME/.gemini/config/plugins/grill-me" ]; then
        rm -rf "$HOME/.gemini/config/plugins/grill-me"
        echo "    Removed legacy Antigravity plugin dir: ~/.gemini/config/plugins/grill-me"
    fi
}

install_codex_prompt() {
    local name="$1"
    local source="$2/SKILL.md"
    local target="$CODEX_PROMPTS_DIR/$name.md"
    ensure_symlink "$source" "$target" "      "
}

install_gemini_command() {
    local name="$1"
    local source="$2/SKILL.md"
    local target="$GEMINI_COMMANDS_DIR/$name.toml"

    local description
    description="$(awk '
        /^---$/ { if (in_fm) exit; in_fm=1; next }
        in_fm && /^description:/ {
            sub(/^description:[[:space:]]*/, "")
            gsub(/^["'\'']|["'\'']$/, "")
            gsub(/\\/, "\\\\")
            gsub(/"/, "\\\"")
            print
            exit
        }
    ' "$source")"

    mkdir -p "$GEMINI_COMMANDS_DIR"
    local tmp="${target}.tmp-${STAMP}"
    printf 'description = "%s"\nprompt = """\nRead and follow %s and apply it to this task.\n"""\n' "$description" "$source" > "$tmp"

    if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        rm "$tmp"
        return 0
    fi

    if [ -e "$target" ] && [ ! -L "$target" ]; then
        mv "$target" "${target}.bak-${STAMP}"
    fi
    mv "$tmp" "$target"
}

SKILL_DIRS=()
while IFS= read -r -d '' skill_md; do
    SKILL_DIRS+=("$(dirname "$skill_md")")
done < <(find "$SCRIPT_DIR/skills/engineering" "$SCRIPT_DIR/skills/productivity" -maxdepth 2 -name SKILL.md -print0 | sort -z)

if [ ${#SKILL_DIRS[@]} -eq 0 ]; then
    echo "ERROR: No promoted skills found under $SCRIPT_DIR/skills/{engineering,productivity}" >&2
    exit 1
fi

cleanup_stale_links

if has_target antigravity; then
    ensure_plugin_manifest
fi

echo "==> Installing ${#SKILL_DIRS[@]} workflow-principal skills (target: $TARGET)"
for src in "${SKILL_DIRS[@]}"; do
    name="$(basename "$src")"
    echo "==> $name"
    if has_target claude; then
        ensure_symlink "$src" "$CLAUDE_SKILLS_DIR/$name" "      "
    fi
    if has_target cursor; then
        ensure_symlink "$src" "$CURSOR_SKILLS_DIR/$name" "      "
    fi
    if has_target claude || has_target cursor || has_target codex || has_target opencode; then
        ensure_symlink "$src" "$AGENTS_SKILLS_DIR/$name" "      "
    fi
    if has_target opencode; then
        ensure_symlink "$src" "$OPENCODE_SKILL_DIR/$name" "      "
    fi
    if has_target antigravity; then
        ensure_symlink "$src" "$ANTIGRAVITY_SKILLS_DIR/$name" "      "
    fi
    if has_target codex; then
        install_codex_prompt "$name" "$src"
    fi
    if has_target gemini; then
        install_gemini_command "$name" "$src"
    fi
    if has_target claude-desktop; then
        echo "    → $CLAUDE_DESKTOP_UPLOADS_DIR/$name.zip"
        write_claude_desktop_skill_zip "$name" "$src"
    fi
done

if has_target claude-desktop; then
    echo "Claude Desktop does not load files on disk."
    echo "Upload each zip in ~/.claude-desktop-uploads/ via Customize → Skills → Add → Upload skill."
    echo "If the sidebar says Plugins, use Upload skill there. The archive root must be <name>/SKILL.md."
    echo "Only promoted skills (engineering and productivity) are packaged. misc and in-progress are not."
fi

docs_config_file() {
    printf '%s/project-docs/docs-root\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

expand_docs_path() {
    local p="$1"
    case "$p" in
        "~") p="$HOME" ;;
        "~/"*) p="$HOME/${p#~/}" ;;
    esac
    case "$p" in
        /*) ;;
        *) p="$(pwd)/$p" ;;
    esac
    printf '%s\n' "$p"
}

apply_docs_permissions() {
    local path="$1"
    if has_target claude; then
        local settings="$HOME/.claude/settings.json"
        mkdir -p "$HOME/.claude"
        [ -f "$settings" ] || printf '%s\n' '{}' > "$settings"
        if require_jq_warn "$settings"; then
            local updated
            if updated="$(jq --arg path "$path" '
                .permissions = (.permissions // {})
                | .permissions.additionalDirectories = ((.permissions.additionalDirectories // []) + [$path] | unique)
            ' "$settings")"; then
                printf '%s\n' "$updated" > "$settings"
                echo "    Claude Code: permissions.additionalDirectories includes $path"
            fi
        fi
    fi

    if has_target cursor; then
        local sandbox="$HOME/.cursor/sandbox.json"
        mkdir -p "$HOME/.cursor"
        [ -f "$sandbox" ] || printf '%s\n' '{"type":"workspace_readwrite","additionalReadwritePaths":[]}' > "$sandbox"
        if require_jq_warn "$sandbox"; then
            local updated
            if updated="$(jq --arg path "$path" '
                .additionalReadwritePaths = ((.additionalReadwritePaths // []) + [$path] | unique)
                | if .type == null then .type = "workspace_readwrite" else . end
            ' "$sandbox")"; then
                printf '%s\n' "$updated" > "$sandbox"
                echo "    Cursor: additionalReadwritePaths includes $path"
            fi
        fi
    fi

    if has_target antigravity; then
        echo "    Antigravity: grant access to $path when prompted (or add to Permission Grants in Settings)."
    fi
}

configure_docs_root() {
    local config_file existing="" chosen=""
    config_file="$(docs_config_file)"
    if [ -f "$config_file" ]; then
        existing="$(sed -n '1p' "$config_file" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    fi

    if [ -n "$DOCS_ROOT_ARG" ]; then
        chosen="$(expand_docs_path "$DOCS_ROOT_ARG")"
    elif [ -n "$existing" ]; then
        chosen="$(expand_docs_path "$existing")"
        echo "==> Docs folder unchanged: $chosen"
        mkdir -p "$chosen"
        apply_docs_permissions "$chosen"
        return 0
    elif [ -t 0 ]; then
        printf 'Folder for external project docs? (leave blank to configure later): '
        read -r chosen || true
        if [ -z "$chosen" ]; then
            echo "Docs folder not set. Re-run with --docs-root <path>, or the agent will ask later."
            return 0
        fi
        chosen="$(expand_docs_path "$chosen")"
    else
        echo "==> Docs folder not set (non-interactive)."
        echo "    Re-run: bash install-workflow-principal.sh --docs-root <path>"
        echo "    Or set PROJECT_DOCS_ROOT for one shell. The agent will ask before writing docs."
        return 0
    fi

    mkdir -p "$(dirname "$config_file")" "$chosen"
    printf '%s\n' "$chosen" > "$config_file"
    echo "==> Docs folder: $chosen"
    apply_docs_permissions "$chosen"
}

echo ""
configure_docs_root

echo ""
echo "==> Done! Principal Workflow Engineer toolkit installed (target: $TARGET, ${#SKILL_DIRS[@]} skills)"
