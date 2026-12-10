---
name: project-docs
description: "Author, update, scope, or merge external per-project documentation for any codebase or programming language. Stores docs in an external bare-git worktree repo per branch, runs discovery before authoring, dispatches parallel read-only unit analyzers for brownfield repos, and enforces ownership markers and a strict no-overwrite contract. Supports --greenfield, --brownfield, --docs-dir, --expand, --scope, and --merge."
---

# Project Docs (`/project-docs`)

Builds or updates a structured documentation set for **any** codebase (backend, web, mobile, CLI, library, monorepo: any language). Docs are stored **outside** the project repo in a per-project bare git repository with one worktree per branch, and follow the discovery-before-authoring protocol: never overwriting a `co-owned` or `human-owned` file without proposing a diff and getting approval.

- **Without `--scope`**: writes three required project files (`{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`). Creates `MEMORIES.md` and `TECH_DEBT.md` lazily only when there is something to record. Never auto-creates unit `FEATURE.md` files.
- **With `--scope`**: writes `{docs_dir}/units/<unit>/FEATURE.md` or `{docs_dir}/flows/<slug>/FEATURE.md`, plus a lazy unit `MEMORIES.md`. Does **not** regenerate `STRUCTURE.md` or `TECH.md`. Patches the `PRODUCT.md` flow index only (status `documented-at <path>`). `TECH_DEBT.md` stays the project-wide ledger.
- **With `--merge <branch>`**: merges that docs branch into the current branch's docs. No analyzer. Follow [Merge](#merge) below.

---

## Parse input

From the user's arguments (`$ARGUMENTS` or natural-language flags):

- `mode = GREENFIELD` if `--greenfield`, `BROWNFIELD` if `--brownfield`, else auto-detect (Step 1)
- `docs_dir_override` = value of `--docs-dir` or `null`. When set, bypasses `<docs-root>` and uses that path as `{docs_dir}`
- `expand_flow` = value of `--expand` or `null`
- `scope_arg` = value of `--scope` or `null`
- `scoped = true` if `scope_arg` is set, else `false`
- `merge_branch` = value of `--merge` or `null`

`--docs-dir` and `--scope` are independent. `--scope` chooses the unit inside `{docs_dir}`; it does not place files next to source code.

If `merge_branch` is set, skip Steps 1–6 and follow [Merge](#merge). `--scope` and `--expand` do not apply.

---

## Step 0: Resolve `{docs_dir}`

`<docs-root>` is a machine-level folder (not a git repo itself). Each project gets one bare git repo inside it (`<docs-root>/<project_key>/`), with one worktree per branch (`<branch>` with `/` replaced by `--`).

1. If `docs_dir_override` is set: `{docs_dir}` is that path. Skip `scripts/project-docs-dir.sh` and continue at Step 1.
2. From the project root, run:
   ```bash
   bash "<skill_dir>/scripts/project-docs-dir.sh" --project "<project-root>" --read
   ```
   (Resolve `<skill_dir>` from the location of this `SKILL.md`.)
3. Handle `mode`:
   - `unconfigured` or `missing`: ask the user which absolute folder should hold project docs on this machine. Do not invent a default. Once they answer, if `../../../install-workflow-principal.sh` exists relative to the real resolved directory of this `SKILL.md`, run:
     ```bash
     bash "<installer_path>" --docs-root "<absolute-path>"
     ```
     Otherwise run:
     ```bash
     bash "<skill_dir>/scripts/project-docs-dir.sh" --set-root "<absolute-path>"
     ```
     Then re-run `--project "<project-root>" --read`. Do not write docs into the project repo while waiting.
   - `detached` or `not-git`: **STOP** and report the script's reason. Do not read or write external docs until on a branch.
   - `external`: remember `docs_dir`, `reading_from`, `state`, `project_branch`, `default_branch`, and `project_key`.
4. If `state` is `new-branch`: tell the user this branch has no docs yet and reads come from `<reading_from>`. The docs branch is created at the first write (Step 6), not now.

---

## Step 1: Detect project, stack, and mode

1. Inspect the project root for build/package manifests and config files (e.g., `package.json`, `tsconfig.json`, `settings.gradle` / `settings.gradle.kts` / `build.gradle.kts`, `pom.xml`, `go.mod`, `Cargo.toml`, `pyproject.toml` / `requirements.txt`, `Package.swift`, `pubspec.yaml`, `Gemfile`, `composer.json`, `*.sln` / `*.csproj`, `CMakeLists.txt` / `Makefile`, `Dockerfile`, `.github/workflows/`).
2. If no manifest exists, inspect the top-level directory and source file extensions to identify the language(s) and layout.
3. Record `detected_stack`: language(s), framework(s), build/test tools, and versions found in manifests.
4. If `mode` is not set:
   - Non-empty source directories (e.g., `src/`, `app/`, `lib/`, `pkg/`, `internal/`, `cmd/`, or equivalent source tree) and no `{docs_dir}/PRODUCT.md` → `BROWNFIELD`.
   - Empty/new repo with no meaningful source files → `GREENFIELD`.

---

## Step 2: Load working standard

Authority order (highest wins):

1. Repo rules: `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md`, `.github/copilot-instructions.md`
2. `confirmed` memories on this docs branch (`{docs_dir}/MEMORIES.md` and applicable unit `MEMORIES.md`)
3. Existing project docs in `{docs_dir}`: `TECH.md` project rules, `STRUCTURE.md`, `PRODUCT.md`, in-scope `FEATURE.md`, and `TECH_DEBT.md`
4. Any optional domain/language skill active in the session (e.g., `android-standards`, `react-native-standards`, `agent-tooling`): never required.

Read whichever exist of `{docs_dir}/PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md`. Name missing project files in one line and continue: missing files do not block `/project-docs`. Unit `FEATURE.md` and `MEMORIES.md` are read at the end of Step 3 once the unit path is known.

---

## Step 3: Resolve `--scope`

If `scoped = false`, skip this step and set `unit_path`, `unit_docs_dir`, `unit_type`, `file_list`, `unit_feature_md`, `unit_memories_md` to `null`.

### 3a: Existing directory

If `scope_arg` is an existing directory (relative to `project_root` or absolute):

1. Normalize to a path relative to `project_root`. Call it `unit_path`.
2. Let `basename` be the last path segment and `parent` be the parent directory.
3. **Refuse if not feature/module scale**: STOP with the message below if:
   - `basename` is a bare technical layer (`screens`, `views`, `pages`, `components`, `widgets`, `hooks`, `controllers`, `handlers`, `services`, `repositories`, `models`, `entities`, `dto`, `utils`, `helpers`, `common`, `shared`, `types`, `constants`, `assets`, `config`, `middleware`) AND `parent` is `project_root` or a top-level source root (`src/`, `app/`, `lib/`, `pkg/`, `internal/`, `cmd/`, `src/shared/`).
   - `basename` is `features` or `modules` AND `unit_path` contains more than one child feature/module directory.
   - Message: `` `--scope {path}` is a top-level layer (or container), not a feature/module. Pass a nested unit directory (e.g. `src/features/orders`, `internal/billing`) or a flow slug (e.g. `orders`). ``
4. `unit_docs_dir` = `{docs_dir}/units/{unit_path}`
5. `unit_type`: `feature_module` if inside `features/` or `modules/`, `service` if a service/cmd root, `package` if a library package, else `layer_directory` (shared capability folder).
6. `file_list` = `null` (analyzer walks `unit_path`).

### 3b: Flow slug (not a directory)

If `scope_arg` is **not** an existing directory:

1. Sanitize to a slug: lowercase, spaces/underscores to hyphens. Call it `slug`.
2. Derive name variants: `snake` (`order_detail`), `pascal` (`OrderDetail`), `camel` (`orderDetail`).
3. Build `file_list` by globbing inside `project_root` for `**/*{slug}*`, `**/*{snake}*`, `**/*{pascal}*`, `**/*{camel}*` across source files, excluding `.git`, `node_modules`, `dist`, `build`, `out`, `target`, `vendor`, `.venv`, `venv`, `__pycache__`, `.gradle`, `.idea`, `.next`, `.expo`, `Pods`, `DerivedData`, `coverage`. Deduplicate.
4. If `file_list` is empty → STOP: `"No files matched slug '{slug}'. Pass an existing directory or a slug that matches source files."`
5. If `file_list` has more than 80 files → STOP: `"Slug '{slug}' matched {n} files: too broad for feature scale. Pass a directory instead."`
6. `unit_docs_dir` = `{docs_dir}/flows/{slug}`
7. `unit_path` = `project_root` (constrained by `file_list`)
8. `unit_type` = `route_group`

### 3c: Unit doc paths

- `unit_feature_md` = `{unit_docs_dir}/FEATURE.md`
- `unit_memories_md` = `{unit_docs_dir}/MEMORIES.md`

If `{docs_dir}/PRODUCT.md` does not exist: continue, but warn: `"Project docs are missing ({docs_dir}/PRODUCT.md). Writing unit FEATURE.md only. Run /project-docs without --scope for the project map."` Do **not** silently run a full project `/project-docs`.

Read `unit_feature_md` and `unit_memories_md` if they exist. Missing unit files do not stop this command.

---

## Step 4: Discovery scan

Scan for existing documentation sources in this order, including `{docs_dir}/**/*.md` (and `unit_docs_dir` + `{docs_dir}/**/FEATURE.md` when `scoped = true`):

| Path pattern | Role |
|---|---|
| `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.cursorrules`, `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md`, `.github/copilot-instructions.md` | Authoritative repo rules |
| `{docs_dir}/**/*.md` | External agent docs for this branch (ignore `{docs_dir}/agents/**`, `{docs_dir}/specs/**`, and `{docs_dir}/research/**`, which belong to sibling `workflow-principal` skills) |
| `docs/**/*.md`, `README.md`, `adr/**/*.md`, `decisions/**/*.md` | Human-authored team docs (read-only input; stay in repo) |
| `GLOSSARY.md`, `GLOSSARY-MAP.md`, `CONTEXT.md`, `CONTEXT-MAP.md`, `docs/agents/*`, `.scratch/**`, or repo files whose frontmatter `updated-by` contains `/project-docs` or `/rn-` | Legacy agent docs left inside the repo (`MIGRATE`: fold glossary terms into `{docs_dir}/PRODUCT.md` or unit `FEATURE.md` `## Glossary`, move `docs/agents/{issue-tracker,triage-labels}.md` to `{docs_dir}/agents/` and `.scratch/**` to `{docs_dir}/specs/`, and ask before deleting from the repo) |

Classify each hit:
- **ADOPT**: already covers what is needed; reference, do not duplicate.
- **EXTEND**: partially covers the area; propose additions only.
- **CONFLICT**: two sources disagree; surface to the user before writing.
- **MIGRATE**: agent doc still inside the project repo; offer to copy into `{docs_dir}` and ask before deleting from the repo.

If `scoped = false` and legacy agent filenames exist in the repo (`docs/BUSINESS_FLOWS.md`, `docs/ARCHITECTURE.md`, `docs/STANDARDS.md`, `docs/STACK.md`), fold them into `PRODUCT.md` / `STRUCTURE.md` / `TECH.md` under `{docs_dir}`, show diffs, and ask before deleting the old files from the repo. Skip legacy folding when `scoped = true`.

Output a brief discovery summary:
```
Discovery:
  ADOPT:    [list]
  EXTEND:   [list]
  MIGRATE:  [list]
  MISSING:  [required doc files not found in {docs_dir}]
  CONFLICT: [disagreements: user must resolve]
```

---

## Step 5: Brownfield analysis or greenfield interview

### Brownfield

Read `<skill_dir>/references/analyzer-prompt.md` and dispatch read-only analysis units:
- **Unscoped (`scoped = false`)**: group the codebase by feature module, package, service, or route group, and dispatch one analyzer subagent per unit **in parallel**, each started with a fresh context window (fall back to sequential unit-by-unit analysis if the current tool has no subagent mechanism).
- **Scoped (`scoped = true`)**: dispatch **one** analyzer for `unit_path` / `file_list`, started with a fresh context window.

Pass absolute paths for: `detected_stack`, `product_path`, `structure_path`, `tech_path`, `tech_debt_path`, `feature_path` (this unit's `FEATURE.md` if it exists, else `null`), and `memories_path` (list of existing project/unit `MEMORIES.md` files, or `null`). Do not pass unrelated unit files.

### Greenfield

Ask: `"Describe the project's domain, primary users/consumers, and the main workflows (3–5 sentences is enough)."`

Use the answer to populate the required project templates when unscoped, or `FEATURE.md` when scoped. Do not create `FEATURE.md` files on a full run.

---

## Step 6: Prepare the write, then author

Before the first write, when `docs_dir_override` is `null`:

1. Run `bash "<skill_dir>/scripts/project-docs-dir.sh" --project "<project-root>" --write`.
2. If `state=no-repo`: ask the user before running `--init` (explain that it creates a bare git repo and one initial `.gitattributes` commit on `<default_branch>`). On yes, run `--init`, then `--write` if the current branch is not `<default_branch>`.
3. `{docs_dir}` is the `docs_dir` from `--write` (`reading_from` must equal `project_branch`). Rebase `unit_docs_dir` onto this path if Step 3 ran against the default branch's worktree.

When `docs_dir_override` is set, create that directory if needed and do not run `--init`.

### Ownership & No-Overwrite Contract

Every generated file starts with:
```markdown
---
ownership: agent-owned   # or human-owned, co-owned
last-updated: YYYY-MM-DD
updated-by: /project-docs
---
```

1. File does not exist → create from `<skill_dir>/templates/<FILE>.md` (required files only; lazy files only when non-empty).
2. File exists AND is `agent-owned` → regenerate.
3. File exists AND is `co-owned` or `human-owned` (or has no `ownership` frontmatter) → **show a diff and ask for approval** before changing.

### 6a: Scoped mode (`scoped = true`)

Do **not** write or regenerate `{docs_dir}/STRUCTURE.md` or `{docs_dir}/TECH.md`.

- **`FEATURE.md`** (`unit_feature_md`, `co-owned`): merge analyzer YAML (or greenfield answers) into `templates/FEATURE.md`, merging `glossary_terms` into `## Glossary` while preserving existing human-curated definitions and `_Avoid_` lists (or writing `_None yet._` if none exist; never leave raw `{{TERM}}` placeholders). If `expand_flow` is set, write a full block for that flow even if `indexed-only`.
- **`PRODUCT.md`** (`co-owned`): if `{docs_dir}/PRODUCT.md` exists, propose an index-only patch (set Status to `documented-at <relative-path>` for each flow in the unit, adding missing rows). Do **not** add `## Flow:` blocks or rewrite overview/mermaid/open questions.
- **`TECH_DEBT.md`** (`agent-owned`, project ledger): if analyzer YAML has any `tech_debt` items, merge into `{docs_dir}/TECH_DEBT.md` (create from template if missing). Never write `TECH_DEBT.md` into the unit folder.
- **`MEMORIES.md` (unit, `agent-owned`)**: propose each `inferred_memories` item to the user (`Confirm? (yes / no / adjust)`). Write confirmed/inferred rows to `unit_memories_md`, preserving existing `confirmed` entries. Do not create the file if nothing was confirmed and it does not exist.

### 6b: Full project (`scoped = false`)

- **`PRODUCT.md`** (`co-owned`): merge flow YAML from all analyzers into `templates/PRODUCT.md` (domain overview, `## Glossary` merging `glossary_terms` while preserving existing curated definitions and `_Avoid_` lists or writing `_None yet._` if none exist, flow index, system-level mermaid, per-flow blocks up to <=15, consolidated open questions). Scan `{docs_dir}/**/FEATURE.md` first: if a `FEATURE.md` already covers a flow, set index status to `documented-at <path>` and do **not** duplicate the flow block. If `expand_flow` is set and already `documented-at <path>`, tell the user to use `--scope` on that unit instead. Never auto-create `FEATURE.md` files in full mode.
- **`STRUCTURE.md`** (`co-owned`): merge module shape YAML into `templates/STRUCTURE.md`. Do not duplicate `PRODUCT.md` domain text.
- **`TECH.md`** (`co-owned`, `<!-- BEGIN STACK -->`..`<!-- END STACK -->` `agent-owned`): write project-rule overrides only (or `None: repo defaults apply.`). Populate the Stack section from `detected_stack` and manifests.
- **`TECH_DEBT.md`** (`agent-owned`): if analyzer YAML has `tech_debt` items, create from template if missing and merge. Assign `TD-NNNN` IDs per branch and sort by priority descending (`high`, `medium`, `low`). Do not create if empty.
- **`MEMORIES.md` (project, `agent-owned`)**: collect `inferred_memories`, propose each (`Confirm? (yes / no / adjust)`). If a memory's scope sits inside a unit that already has `FEATURE.md` or unit `MEMORIES.md`, prefer that unit file; otherwise write to `{docs_dir}/MEMORIES.md`. Preserve existing `confirmed` entries. Do not create an empty file.

---

## Step 7: Summary and commit

Print a summary:
```
/project-docs complete

Mode: {full | scoped (--scope {scope_arg} → {unit_docs_dir})}
Docs: {docs_dir}  (branch {project_branch})

Files written:
  {created | updated | skipped}

Pending confirmations:
  {proposed memories or diffs awaiting approval}

Next steps:
  - Review written files and adjust anything machine-generated.
  - Confirm or reject proposed memories above.
  - {IF scoped: Run /project-docs without --scope if the project map is still missing.}
  - {IF full: Run /project-docs --scope <unit> to document a specific module or flow.}
```

Then publish `{docs_dir}` (unless `docs_dir_override` points inside the project repo):
- If `PROJECT_DOCS_AUTO_PUBLISH=0`: show `git status --short`, ask before committing, and push only if asked.
- Otherwise, inside `{docs_dir}`:
  1. Run `git status --short`. If empty, stop.
  2. Stage only the docs files this run wrote or edited.
  3. Commit with subject `docs: <YYYY-MM-DD>` (newest `last-updated` among staged files, or today's date) and a one-line body naming the files.
  4. If `git -C "{docs_dir}" remote get-url origin >/dev/null 2>&1` succeeds, push: `git push origin <branch>` (no `-u`, no `--force`, no `git fetch`). If push fails, report and stop. If no `origin` remote is configured, keep the local commit without erroring.

---

## Merge

When `--merge <branch>` is passed (`merge_branch`):

1. Run `scripts/project-docs-dir.sh` with `--read`, then `--write`, so the target worktree exists. Handle `unconfigured`, `missing`, `detached`, and `no-repo` as in Step 0/Step 6 (do not `--init` without consent).
2. Verify source docs branch exists and target worktree is clean (`git status --porcelain` empty). In the project repo, check `git merge-base --is-ancestor <branch> HEAD`; if not an ancestor, ask before continuing.
3. In the target worktree: `git merge --no-ff --no-commit <branch>`.
4. Conflicts in `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, or any `FEATURE.md`: show each conflict, propose a resolution, and ask.
5. `MEMORIES.md` and `TECH_DEBT.md` use `merge=union`, so run:
   ```bash
   bash "<skill_dir>/scripts/project-docs-dir.sh" --check-ids "{docs_dir}"
   ```
   - Same ID, same row → keep one.
   - Same ID, different text → ask.
   - Source-branch row colliding with an existing ID → assign the next free ID in that file, update any matching `TD-` references, and sort active `TECH_DEBT.md` rows by priority then ID.
6. Once resolved, follow Step 7 commit/push with body `merge <branch>` (or `git merge --abort` if rejected). Offer to remove the source worktree (`git worktree remove`) and merged branch (`git branch -d`, never `-D`), defaulting to keeping both.

---

## Flags

| Flag | Description |
|------|-------------|
| `--greenfield` | Skip brownfield analysis; gather requirements interactively |
| `--brownfield` | Force brownfield mode even for a fresh checkout |
| `--docs-dir <path>` | Bypass `<docs-root>` for this run and use this directory as `{docs_dir}` |
| `--expand <flow>` | Write a full block for a flow currently listed as `indexed-only` |
| `--scope <path-or-slug>` | Feature/unit-scale docs (`units/<dir>/FEATURE.md` or `flows/<slug>/FEATURE.md`). Refuses bare top-level layers |
| `--merge <branch>` | Merge `<branch>` docs into the current branch's docs |

---

## Boundaries

- Never overwrite `human-owned` or `co-owned` files without showing a diff and getting approval.
- Never mark an inferred memory as `confirmed` without user approval.
- Never fabricate business rules, file paths, or `file:line` citations. Use `[inferred]` or add to open questions.
- Never author an empty `MEMORIES.md` or `TECH_DEBT.md`.
- Never write agent docs into the project repo unless `--docs-dir` explicitly points there.
- Never `git fetch`, `git switch`, or `git push --force` in the docs repo.
- Dispatch analyzers in parallel when `scoped = false` (where subagents are supported).
- Never regenerate `STRUCTURE.md` or `TECH.md` in scoped mode.
- Never auto-write all `FEATURE.md` files during a full `/project-docs` run.
- Never document a bare top-level technical layer (`screens/`, `controllers/`, `services/`, `utils/`, …) as a feature.
- Never duplicate a `FEATURE.md` flow block into `PRODUCT.md`. Index with `documented-at <path>` instead.
