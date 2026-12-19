#!/bin/bash
# Install the Principal Workflow Engineer toolkit (workflow-principal) for
# Claude Code, Cursor, OpenCode, Antigravity, Codex, Gemini CLI, Gemini.app upload zips, and Claude Desktop upload zips.
# Usage: bash install-workflow-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all] [--uninstall [--dry-run]]
# Idempotent: safe to run multiple times.

set -e

TARGET="all"
UNINSTALL=false
DRY_RUN=false

while [ $# -gt 0 ]; do
    case "$1" in
        --target=*) TARGET="${1#*=}" ;;
        --target)
            shift
            [ -n "${1:-}" ] || { echo "--target requires a value" >&2; exit 1; }
            TARGET="$1"
            ;;
        --uninstall) UNINSTALL=true ;;
        --dry-run) DRY_RUN=true ;;
        -h|--help)
            echo "Usage: bash install-workflow-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all] [--uninstall [--dry-run]]"
            exit 0
            ;;
        *)
            echo "Unknown option: $1 (use --target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all)" >&2
            exit 1
            ;;
    esac
    shift
done

if $DRY_RUN && ! $UNINSTALL; then
    echo "--dry-run only works together with --uninstall" >&2
    exit 1
fi

validate_target() {
    local item
    IFS=',' read -ra _targets <<< "$TARGET"
    for item in "${_targets[@]}"; do
        case "$item" in
            claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all) ;;
            *) echo "Invalid --target '$TARGET' (use claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all)" >&2; exit 1 ;;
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

UNINSTALL_NAME="workflow-principal"
# Tool folders that keep a shared ~/.agents/skills link alive.
UNINSTALL_AGENTS_USERS=".claude/skills .cursor/skills .config/opencode/skill .codex/prompts"
# "shared config|script its hook runs"
UNINSTALL_HOOKS=()

# T3 Code runs Antigravity with its own profile, which reads plugins only from <profile>/config/plugins.
# Identical in every installer that writes Antigravity plugins.
T3_AGY_PROFILES="$HOME/.t3/userdata/providers/antigravity"
T3_AGY_PLUGINS_SRC="$HOME/.gemini/config/plugins"

# Link each existing T3 Code profile's config/plugins to the shared plugin folder.
# Only profiles that already have a config folder are touched. A real folder is never replaced.
link_t3_antigravity_plugins() {
    local profile config plugins
    [ -d "$T3_AGY_PROFILES" ] || return 0
    for profile in "$T3_AGY_PROFILES"/*/; do
        config="${profile%/}/config"
        [ -d "$config" ] || continue
        plugins="$config/plugins"
        if [ -L "$plugins" ] && [ "$(readlink "$plugins")" = "$T3_AGY_PLUGINS_SRC" ]; then
            echo "    T3 Code profile already linked: $plugins"
        elif [ -e "$plugins" ] || [ -L "$plugins" ]; then
            echo "    WARNING: $plugins exists and does not link to $T3_AGY_PLUGINS_SRC. Left unchanged."
        else
            ln -s "$T3_AGY_PLUGINS_SRC" "$plugins"
            echo "    Linked T3 Code profile plugins: $plugins → $T3_AGY_PLUGINS_SRC"
        fi
    done
}

# True while any plugin file is left in the shared folder. plugin.json manifests do not count:
# the uninstall removes a manifest once its own plugin folder is empty.
t3_plugins_in_use() {
    local entry
    while IFS= read -r entry; do
        if ! uninstall_gone "$entry"; then return 0; fi
    done < <(find "$T3_AGY_PLUGINS_SRC" ! -type d ! -name .DS_Store ! -name plugin.json 2>/dev/null)
    return 1
}

# Uninstall pass only. Removes a T3 link that points at the shared folder, unless another
# installed component still has plugin files there.
unlink_t3_antigravity_plugins() {
    local profile plugins
    [ -d "$T3_AGY_PROFILES" ] || return 0
    for profile in "$T3_AGY_PROFILES"/*/; do
        plugins="${profile%/}/config/plugins"
        if [ ! -L "$plugins" ] || [ "$(readlink "$plugins")" != "$T3_AGY_PLUGINS_SRC" ]; then continue; fi
        if uninstall_gone "$plugins"; then continue; fi
        if t3_plugins_in_use; then
            uninstall_keep "$plugins" "other ai-kit plugins still use the shared plugin folder"
        else
            uninstall_remove "$plugins"
        fi
    done
}

uninstall_extra() {
    if has_target antigravity; then unlink_t3_antigravity_plugins; fi
}

# >>> uninstall helpers >>>
# Identical in every installer on purpose: each folder stays self-contained.
#
# --uninstall runs this same installer into an empty temporary HOME to learn what it
# creates, then removes only what matches from the real HOME. No second file list to
# keep in sync. Anything that differs (edited, or from another version) is kept.
# Folders are never deleted, only reported when they end up empty.
UNINSTALL_SELF="$0"
UNINSTALL_ROOT="$(cd "$(dirname "$0")" && pwd)"
UNINSTALL_STAMP="${AI_KIT_UNINSTALL_STAMP:-$(date +%Y%m%d-%H%M%S)}"
UNINSTALL_REMOVED=0
UNINSTALL_KEPT=0
UNINSTALL_BACKUPS=()

# True when a path is absent, or a dry run already listed it for removal.
uninstall_gone() {
    if [ ! -e "$1" ] && [ ! -L "$1" ]; then return 0; fi
    grep -qxF -- "$1" "$UNINSTALL_PLAN"
}

uninstall_keep() {
    echo "    Kept: $1 ($2)"
    UNINSTALL_KEPT=$((UNINSTALL_KEPT + 1))
}

uninstall_remove() {
    local backup
    if $DRY_RUN; then
        echo "    Would remove: $1"
    else
        rm -f "$1"
        echo "    Removed: $1"
    fi
    printf '%s\n' "$1" >> "$UNINSTALL_PLAN"
    UNINSTALL_REMOVED=$((UNINSTALL_REMOVED + 1))
    for backup in "$1".bak-*; do
        if [ -e "$backup" ]; then UNINSTALL_BACKUPS+=("$backup"); fi
    done
}

# Apply a jq filter ($v = value) to a shared config file, with a backup.
# Returns 1 when the file could not be handled, so callers can keep what it points to.
uninstall_edit_json() {
    local file="$1" what="$2" value="$3" filter="$4" before after backup
    if ! command -v jq >/dev/null 2>&1; then
        echo "    WARNING: jq is not installed. Remove $what from $file by hand, then re-run."
        return 1
    fi
    if ! before="$(jq . "$file" 2>/dev/null)" || ! after="$(jq --arg v "$value" "$filter" "$file" 2>/dev/null)"; then
        echo "    WARNING: could not parse $file. Remove $what from it by hand, then re-run."
        return 1
    fi
    if [ "$before" = "$after" ]; then return 0; fi
    UNINSTALL_REMOVED=$((UNINSTALL_REMOVED + 1))
    if $DRY_RUN; then
        echo "    Would remove $what from $file"
        return 0
    fi
    backup="$file.bak-$UNINSTALL_STAMP"
    if [ ! -e "$backup" ]; then cp -p "$file" "$backup"; fi
    # Redirect instead of mv, so a symlinked config and its permissions survive.
    printf '%s\n' "$after" > "$file"
    echo "    Removed $what from $file (backup: $backup)"
}

# Drop hook entries whose command runs $v, in Claude (nested) and Cursor (flat) layouts.
UNINSTALL_HOOK_FILTER='
    def mine: ((.command? // "") | tostring | contains($v));
    def clean:
        if type == "array" then
            map(select(mine | not)
                | if ((.hooks? // null) | type) == "array" and (.hooks | any(.[]; mine))
                  then (.hooks |= map(select(mine | not))) | select(.hooks | length > 0)
                  else . end)
        else . end;
    if (.hooks? | type) == "object" then
        .hooks |= with_entries(.value as $old | .value |= clean
            | select(.value != [] or $old == []))
    else . end'

uninstall_same_zip() {
    local pair
    pair="$(mktemp -d "$UNINSTALL_WORK/zip.XXXXXX")"
    unzip -q "$1" -d "$pair/a" 2>/dev/null && unzip -q "$2" -d "$pair/b" 2>/dev/null \
        && diff -rq "$pair/a" "$pair/b" >/dev/null 2>&1
}

# Generated files can embed the HOME they were written for; compare with it swapped back.
uninstall_same_file() {
    local home_escaped
    if cmp -s "$1" "$2"; then return 0; fi
    case "$1" in *.zip) uninstall_same_zip "$1" "$2"; return ;; esac
    grep -qF -- "$UNINSTALL_REF" "$1" || return 1
    home_escaped="$(printf '%s' "$HOME" | sed 's/[&|\\]/\\&/g')"
    LC_ALL=C sed "s|$UNINSTALL_REF|$home_escaped|g" "$1" | cmp -s - "$2"
}

# Remove one path (relative to HOME) if it is still what this installer creates.
uninstall_path() {
    local ref="$UNINSTALL_REF/$1" real="$HOME/$1" link
    if uninstall_gone "$real"; then return 0; fi
    # Optional hook: true when another installer still needs this path (it reports why).
    if declare -F uninstall_held >/dev/null && uninstall_held "$1"; then return 0; fi
    if printf '%s' "$UNINSTALL_PROTECTED" | grep -qxF -- "$1"; then
        uninstall_keep "$real" "its hook entry is still registered"
    elif [ -L "$real" ]; then
        link="$(readlink "$real")"
        if [ -L "$ref" ] && { [ "$link" = "$(readlink "$ref")" ] || [ "$real" -ef "$ref" ]; }; then
            uninstall_remove "$real"
        elif [[ "$link" == "$UNINSTALL_ROOT/"* ]]; then
            uninstall_remove "$real"
        else
            uninstall_keep "$real" "links elsewhere: $link"
        fi
    elif [ -L "$ref" ]; then
        uninstall_keep "$real" "not a link created by this installer"
    elif [ -f "$real" ] && uninstall_same_file "$ref" "$real"; then
        uninstall_remove "$real"
    else
        uninstall_keep "$real" "differs from what this installer writes"
    fi
}

# ~/.agents/skills is shared by several tools: keep the link while another one uses it.
uninstall_agents_skill() {
    local name source dir user
    name="$(basename "$1")"
    source="$(readlink "$UNINSTALL_REF/$1")"
    for dir in $UNINSTALL_AGENTS_USERS; do
        case "$dir" in
            */prompts) user="$HOME/$dir/$name.md" ;;
            *) user="$HOME/$dir/$name" ;;
        esac
        if uninstall_gone "$user" || [ ! -L "$user" ]; then continue; fi
        if [ "$user" -ef "$source" ] || [ "$user" -ef "$source/SKILL.md" ]; then
            if ! uninstall_gone "$HOME/$1"; then
                uninstall_keep "$HOME/$1" "still used by ~/$dir"
            fi
            return 0
        fi
    done
    uninstall_path "$1"
}

# True when a folder holds no files or links, other than $2 (optional) and .DS_Store.
uninstall_dir_clear() {
    local entry
    while IFS= read -r entry; do
        if [ "$entry" != "${2:-}" ] && ! uninstall_gone "$entry"; then return 1; fi
    done < <(find "$1" ! -type d ! -name .DS_Store)
}

run_uninstall() {
    local spec config script rel dir link item files empty=()
    UNINSTALL_WORK="$(mktemp -d "${TMPDIR:-/tmp}/ai-kit-uninstall.XXXXXX")"
    trap 'rm -rf "$UNINSTALL_WORK"' EXIT
    UNINSTALL_REF="$UNINSTALL_WORK/home"
    UNINSTALL_PLAN="${AI_KIT_UNINSTALL_PLAN:-$UNINSTALL_WORK/plan}"
    UNINSTALL_PROTECTED=""
    files="$UNINSTALL_WORK/files"
    mkdir "$UNINSTALL_REF"
    touch "$UNINSTALL_PLAN"

    echo "==> Uninstalling $UNINSTALL_NAME (target: $TARGET$(if $DRY_RUN; then echo ', dry run'; fi))"
    if ! env -u XDG_CONFIG_HOME HOME="$UNINSTALL_REF" bash "$UNINSTALL_SELF" --target "$TARGET" \
        </dev/null >"$UNINSTALL_WORK/log" 2>&1; then
        echo "ERROR: could not work out what $UNINSTALL_NAME installs. Nothing was removed." >&2
        tail -n 20 "$UNINSTALL_WORK/log" >&2
        exit 1
    fi
    (cd "$UNINSTALL_REF" && find . \( -type f -o -type l \) | sed 's|^\./||' | LC_ALL=C sort) > "$files"

    # Hook entries go first, so a config never points at a script that is already gone.
    for spec in ${UNINSTALL_HOOKS[@]+"${UNINSTALL_HOOKS[@]}"}; do
        config="${spec%%|*}"
        script="${spec#*|}"
        if [ ! -f "$UNINSTALL_REF/$config" ] || ! grep -qF -- "$script" "$HOME/$config" 2>/dev/null; then
            continue
        fi
        if ! uninstall_edit_json "$HOME/$config" "the $(basename "$script") hook" "$script" "$UNINSTALL_HOOK_FILTER"; then
            UNINSTALL_PROTECTED="$UNINSTALL_PROTECTED$script"$'\n'
        fi
    done

    while IFS= read -r rel; do
        case "$rel" in
            .claude/settings.json|.cursor/hooks.json|.cursor/sandbox.json) ;; # shared configs
            .agents/skills/*|.gemini/config/plugins/*/plugin.json) ;;         # handled below
            *) uninstall_path "$rel" ;;
        esac
    done < "$files"

    while IFS= read -r rel; do
        uninstall_agents_skill "$rel"
    done < <(grep '^\.agents/skills/' "$files" || true)

    # Dangling links into this folder: skills or commands renamed or deleted since the install.
    while IFS= read -r dir; do
        for link in "$HOME/$dir"/*; do
            if [ -L "$link" ] && [ ! -e "$link" ] && [[ "$(readlink "$link")" == "$UNINSTALL_ROOT/"* ]] \
                && ! uninstall_gone "$link"; then
                uninstall_remove "$link"
            fi
        done
    done < <(cd "$UNINSTALL_REF" && find . -type l -exec dirname {} \; | sed 's|^\./||' | sort -u)

    if declare -F uninstall_extra >/dev/null; then uninstall_extra; fi

    # A plugin manifest can be shared (rules + skills): remove it with the last plugin file.
    while IFS= read -r rel; do
        if uninstall_gone "$HOME/$rel"; then continue; fi
        if uninstall_dir_clear "$(dirname "$HOME/$rel")" "$HOME/$rel"; then
            uninstall_path "$rel"
        else
            uninstall_keep "$HOME/$rel" "other files in this plugin still need it"
        fi
    done < <(grep '^\.gemini/config/plugins/.*/plugin\.json$' "$files" || true)

    while IFS= read -r dir; do
        if [ -d "$HOME/$dir" ] && uninstall_dir_clear "$HOME/$dir"; then empty+=("$HOME/$dir"); fi
    done < <(sed -n -E 's#^(\.gemini/config/plugins/[^/]+|\.gemini/plugins/[^/]+|\.gemini/gemini-app-uploads|\.claude-desktop-uploads)/.*#\1#p' "$files" | sort -u)

    if [ ${#empty[@]} -gt 0 ]; then
        echo "    Empty kit folders left in place (safe to delete by hand):"
        for item in "${empty[@]}"; do echo "      $item"; done
    fi
    if [ ${#UNINSTALL_BACKUPS[@]} -gt 0 ]; then
        echo "    Backups from earlier installs (not restored; move one back if you want it):"
        for item in "${UNINSTALL_BACKUPS[@]}"; do echo "      $item"; done
    fi
    if $DRY_RUN; then
        echo "==> Dry run: $UNINSTALL_REMOVED to remove, $UNINSTALL_KEPT to keep. Nothing was changed."
    else
        echo "==> $UNINSTALL_NAME: $UNINSTALL_REMOVED removed, $UNINSTALL_KEPT kept."
    fi
    if [ "$UNINSTALL_KEPT" -gt 0 ]; then
        echo "    For files kept as \"differs\": delete them by hand, or re-run the installer (it replaces them) and uninstall again."
    fi
}

if $UNINSTALL; then
    run_uninstall
    exit 0
fi
# <<< uninstall helpers <<<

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
GEMINI_APP_UPLOADS_DIR="$HOME/.gemini/gemini-app-uploads"

require_jq_warn() {
    if ! command -v jq >/dev/null 2>&1; then
        echo ""
        echo "WARNING: jq is not installed. Cannot auto-update $1."
        echo "Install jq (brew install jq / apt install jq) and re-run, or add the entry manually."
        return 1
    fi
    return 0
}

# Idempotently symlink source → target. $3 = indent for output.
# (Identical in every installer on purpose — each folder stays self-contained.)
ensure_symlink() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local parent
    parent="$(dirname "$target")"

    mkdir -p "$parent"

    # Already the correct symlink — skip.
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
        echo "${pad}Backing up existing file/dir → $backup"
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

write_gemini_app_upload_zip() {
    local name="$1"
    local source_dir="$2"
    local dest="$GEMINI_APP_UPLOADS_DIR/$name.zip"
    local tmp
    if ! command -v zip >/dev/null 2>&1; then
        echo "      WARNING: zip is missing. Upload this folder instead: $source_dir"
        return 0
    fi
    mkdir -p "$GEMINI_APP_UPLOADS_DIR"
    tmp="${dest}.tmp-${STAMP}"
    rm -f "$tmp"
    (
        cd "$source_dir" || exit 1
        zip -qr -X "$tmp" . -x '*.DS_Store' -x '__MACOSX/*'
    )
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
  "description": "Principal software engineering and productivity workflow skills (including project-docs).",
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
    echo "==> [antigravity] Linking T3 Code profiles to the plugin folder..."
    link_t3_antigravity_plugins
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
    if has_target gemini-app; then
        write_gemini_app_upload_zip "$name" "$src"
    fi
    if has_target claude-desktop; then
        echo "    → $CLAUDE_DESKTOP_UPLOADS_DIR/$name.zip"
        write_claude_desktop_skill_zip "$name" "$src"
    fi
done

if has_target gemini-app; then
    echo "Gemini.app: upload each zip in ~/.gemini/gemini-app-uploads/ via Customize → Skills → Create → Upload."
fi
if has_target claude-desktop; then
    echo "Claude Desktop does not load files on disk."
    echo "Upload each zip in ~/.claude-desktop-uploads/ via Customize → Skills → Add → Upload skill."
    echo "If the sidebar says Plugins, use Upload skill there. The archive root must be <name>/SKILL.md."
    echo "Only promoted skills (engineering and productivity) are packaged. misc and in-progress are not."
fi


echo ""
echo "==> Done! Principal Workflow Engineer toolkit installed (target: $TARGET, ${#SKILL_DIRS[@]} skills)"
