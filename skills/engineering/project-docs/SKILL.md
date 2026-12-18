---
name: project-docs
description: "Author, update, or scope structured project documentation for any codebase or programming language. Writes ordinary files into a docs folder (default docs/ inside the project repo, or another folder the user agrees to on first use), runs discovery before authoring, dispatches parallel read-only unit analyzers for brownfield repos, and enforces ownership markers and a strict no-overwrite contract. Supports --greenfield, --brownfield, --expand, and --scope."
---

# Project Docs (`/project-docs`)

Builds or updates a structured documentation set for **any** codebase (backend, web, mobile, CLI, library, monorepo: any language). The docs are ordinary files in one folder the user agrees to: `docs/` inside the project repository by default, or another folder (inside or outside the repo, such as `~/Docs/my-app`). Nothing is committed or pushed by this skill.

- **Without `--scope`**: writes three required files (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`). Creates `MEMORIES.md` and `TECH_DEBT.md` lazily, only when there is something to record. Never auto-creates unit `FEATURE.md` files.
- **With `--scope`**: writes `units/<unit>/FEATURE.md` or `flows/<slug>/FEATURE.md`, plus a lazy unit `MEMORIES.md`. Does **not** regenerate `STRUCTURE.md` or `TECH.md`. Patches the `PRODUCT.md` flow index only (status `documented-at <path>`). `TECH_DEBT.md` stays the project-wide ledger.

---

## Parse input

- `mode = GREENFIELD` if `--greenfield`, `BROWNFIELD` if `--brownfield`, else auto-detect (Step 1)
- `expand_flow` = value of `--expand` or `null`
- `scope_arg` = value of `--scope` or `null`
- `scoped = true` if `scope_arg` is set, else `false`

---

## Step 0: Resolve the docs folder

Run from the project root:

```bash
bash "<skill_dir>/scripts/project-docs-dir.sh" --project "<project-root>" --read
```

(`<skill_dir>` is the folder containing this `SKILL.md`.) The script prints `key=value` lines. Handle `mode`:

- `not-git`: **STOP**. Project docs need a git checkout.
- `configured`: use `docs_dir` as `{docs_dir}`. Continue.
- `unnamed`: no folder is set and `docs/` does not exist. Ask: *"Save project docs in `<project_root>/docs/`? (yes / another folder)"*.
  - Yes: run `--set-dir docs`.
  - Another folder: ask for its path. A relative path is inside the repo. An absolute path or a `~/` path can be anywhere. Then run `--set-dir <path>`.
- `name-taken`: no folder is set, but `docs/` already exists and was not written by this skill. Ask: *"`docs/` already exists and is not a project-docs folder. Use it as is, or pick another folder name?"*
  - Use it: run `--set-dir docs`. This adopts the existing folder.
  - Another name: ask for it, then run `--set-dir <name>`.

The choice is stored in this clone's `.git/config` (`project-docs.dir`). It is not committed. On other clones the folder is found again from its files (`updated-by: /project-docs`, or an `ownership` value from Step 6 in a standard docs file such as `PRODUCT.md` or `FEATURE.md`), or the agent asks once.

Do not write any docs before the folder is `configured`. `--set-dir` is the only command that stores the choice; run it only after the user answers.

---

## Step 1: Detect project, stack, and mode

1. Inspect the project root for build/package manifests (e.g., `package.json`, `tsconfig.json`, `settings.gradle` / `settings.gradle.kts` / `build.gradle.kts`, `pom.xml`, `go.mod`, `Cargo.toml`, `pyproject.toml` / `requirements.txt`, `Package.swift`, `pubspec.yaml`, `Gemfile`, `composer.json`, `*.sln` / `*.csproj`, `CMakeLists.txt` / `Makefile`, `Dockerfile`, `.github/workflows/`).
2. If no manifest exists, inspect the top-level directory and source extensions to identify language(s) and layout.
3. Record `detected_stack`: language(s), framework(s), build/test tools, and versions found in manifests.
4. If `mode` is not set:
   - Non-empty source directories (e.g., `src/`, `app/`, `lib/`, `pkg/`, `internal/`, `cmd/`) and no `{docs_dir}/PRODUCT.md` → `BROWNFIELD`.
   - Empty or new repo with no meaningful source files → `GREENFIELD`.

---

## Step 2: Load working standard

Authority order (highest wins):

1. Repo rules: `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md`, `.github/copilot-instructions.md`
2. `confirmed` memories in `{docs_dir}/MEMORIES.md` and applicable unit `MEMORIES.md`
3. Existing docs in `{docs_dir}`: `TECH.md` project rules, `STRUCTURE.md`, `PRODUCT.md`, in-scope `FEATURE.md`, and `TECH_DEBT.md`
4. Any optional domain or language skill active in the session: never required.

Read whichever of `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, `MEMORIES.md`, and `TECH_DEBT.md` exist. Name missing files in one line and continue. Unit files are read in Step 3.

---

## Step 3: Resolve `--scope`

If `scoped = false`, skip this step.

### 3a: Existing directory

If `scope_arg` is an existing directory (relative to the project root or absolute):

1. Normalize to a path relative to the project root. Call it `unit_path`.
2. Let `basename` be the last segment and `parent` its parent.
3. **Refuse if not feature/module scale**: STOP if:
   - `basename` is a bare technical layer (`screens`, `views`, `pages`, `components`, `widgets`, `hooks`, `controllers`, `handlers`, `services`, `repositories`, `models`, `entities`, `dto`, `utils`, `helpers`, `common`, `shared`, `types`, `constants`, `assets`, `config`, `middleware`) AND `parent` is the project root or a top-level source root (`src/`, `app/`, `lib/`, `pkg/`, `internal/`, `cmd/`).
   - `basename` is `features` or `modules` AND `unit_path` contains more than one child feature/module directory.
   - Message: `` `--scope {path}` is a top-level layer (or container), not a feature/module. Pass a nested unit directory (e.g. `src/features/orders`, `internal/billing`) or a flow slug (e.g. `orders`). ``
4. `unit_docs_dir` = `{docs_dir}/units/{unit_path}`
5. `unit_type`: `feature_module` if inside `features/` or `modules/`, `service` if a service or cmd root, `package` if a library package, else `layer_directory`.

### 3b: Flow slug

If `scope_arg` is not an existing directory:

1. Sanitize to a slug: lowercase, spaces and underscores to hyphens.
2. Derive `snake`, `pascal`, and `camel` variants.
3. Build `file_list` by globbing `project_root` for `**/*{slug}*`, `**/*{snake}*`, `**/*{pascal}*`, `**/*{camel}*` over source files, excluding `.git`, `node_modules`, `dist`, `build`, `out`, `target`, `vendor`, `.venv`, `venv`, `__pycache__`, `.gradle`, `.idea`, `.next`, `.expo`, `Pods`, `DerivedData`, `coverage`, and `{docs_dir}`. Deduplicate.
4. If `file_list` is empty → STOP: `"No files matched slug '{slug}'. Pass an existing directory or a slug that matches source files."`
5. If `file_list` has more than 80 files → STOP: `"Slug '{slug}' matched {n} files: too broad for feature scale. Pass a directory instead."`
6. `unit_docs_dir` = `{docs_dir}/flows/{slug}`
7. `unit_path` = project root, constrained by `file_list`.
8. `unit_type` = `route_group`.

### 3c: Unit doc paths

- `unit_feature_md` = `{unit_docs_dir}/FEATURE.md`
- `unit_memories_md` = `{unit_docs_dir}/MEMORIES.md`

If `{docs_dir}/PRODUCT.md` does not exist, warn: `"Project docs are missing ({docs_dir}/PRODUCT.md). Writing unit FEATURE.md only. Run /project-docs without --scope for the project map."` Do **not** silently run a full project `/project-docs`.

Read `unit_feature_md` and `unit_memories_md` if they exist.

---

## Step 4: Discovery scan

Scan for existing documentation sources:

| Path pattern | Role |
|---|---|
| `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.cursorrules`, `.cursor/rules/**/*.{md,mdc}`, `.claude/rules/**/*.md`, `.github/copilot-instructions.md` | Authoritative repo rules |
| `{docs_dir}/**/*.md` | Existing project docs (ignore `{docs_dir}/agents/**`, `{docs_dir}/specs/**`, and `{docs_dir}/research/**`, which belong to sibling skills) |
| `docs/**/*.md`, `README.md`, `adr/**/*.md`, `decisions/**/*.md` | Team docs (read-only input). If `{docs_dir}` is `docs/`, the files inside it are the project docs, not team docs |
| `GLOSSARY.md`, `CONTEXT.md`, `CONTEXT-MAP.md`, `docs/agents/*`, `.scratch/**`, or files whose frontmatter `updated-by` names an older workflow | Legacy agent docs outside `{docs_dir}`: fold them in |

Classify each hit:
- **ADOPT**: already covers what is needed; reference, do not duplicate.
- **EXTEND**: partially covers the area; propose additions only.
- **CONFLICT**: two sources disagree; surface to the user before writing.
- **MIGRATE**: legacy agent doc outside `{docs_dir}`; offer to fold it into `{docs_dir}`. Ask before deleting or editing the original.

For `scoped = false`, legacy names (`docs/BUSINESS_FLOWS.md`, `docs/ARCHITECTURE.md`, `docs/STANDARDS.md`, `docs/STACK.md`) fold into `PRODUCT.md` / `STRUCTURE.md` / `TECH.md`. Show the diff and ask before removing the old file. Skip this when `scoped = true`.

Output a brief summary:
```
Discovery:
  ADOPT:    [list]
  EXTEND:   [list]
  MIGRATE:  [list]
  MISSING:  [required files not found in {docs_dir}]
  CONFLICT: [disagreements: user must resolve]
```

---

## Step 5: Brownfield analysis or greenfield interview

### Brownfield

Read `<skill_dir>/references/analyzer-prompt.md` and dispatch read-only analysis units, each in a fresh context window:

- **Unscoped**: group the codebase by feature module, package, service, or route group. One analyzer per unit, **in parallel** (fall back to sequential if the harness has no subagents).
- **Scoped**: one analyzer for `unit_path` or `file_list`.

Pass absolute paths for: `detected_stack`, `product_path`, `structure_path`, `tech_path`, `tech_debt_path`, `feature_path` (this unit's `FEATURE.md` if it exists, else `null`), and `memories_path` (existing project and unit `MEMORIES.md` files, or `null`). Do not pass unrelated unit files.

### Greenfield

Ask: `"Describe the project's domain, primary users or consumers, and the main workflows (3 to 5 sentences is enough)."`

Use the answer to populate the required templates (unscoped) or `FEATURE.md` (scoped). Do not create `FEATURE.md` files on a full run.

---

## Step 6: Author

Use the folder from Step 0. Do not write anything while `mode` is not `configured`.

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
3. File exists AND is `co-owned` or `human-owned` (or has no `ownership` frontmatter) → **show a diff and ask for approval** before changing it.

### 6a: Scoped mode (`scoped = true`)

Do **not** write or regenerate `{docs_dir}/STRUCTURE.md` or `{docs_dir}/TECH.md`.

- **`FEATURE.md`** (`unit_feature_md`, `co-owned`): merge analyzer YAML (or greenfield answers) into `templates/FEATURE.md`, merging `glossary_terms` into `## Glossary` while keeping existing human-written definitions and `_Avoid_` lists. If `expand_flow` is set, write a full block for that flow even if `indexed-only`.
- **`PRODUCT.md`** (`co-owned`): if it exists, propose an index-only patch: set Status to `documented-at <path>` for each flow in the unit, adding missing rows. Do **not** add `## Flow:` blocks or rewrite the overview, diagram, or open questions.
- **`TECH_DEBT.md`** (`agent-owned`, project ledger): if analyzer YAML has `tech_debt` items, merge them in (create from template if missing). Never write tech debt into the unit folder.
- **Unit `MEMORIES.md`** (`agent-owned`): propose each `inferred_memories` item (`Confirm? (yes / no / adjust)`). Write confirmed or inferred rows, preserving existing `confirmed` entries. Do not create the file if nothing was confirmed.

### 6b: Full project (`scoped = false`)

- **`PRODUCT.md`** (`co-owned`): merge flow YAML from all analyzers into `templates/PRODUCT.md`: overview, `## Glossary`, flow index, one system-level mermaid diagram, per-flow blocks (up to 15; ask which to expand beyond that), and consolidated open questions. Before writing a flow block, scan `{docs_dir}/**/FEATURE.md`. If a `FEATURE.md` already covers the flow, set its index status to `documented-at <path>` and do not duplicate the block. If `expand_flow` is set and the flow is already `documented-at <path>`, tell the user to use `--scope` on that unit.
- **`STRUCTURE.md`** (`co-owned`): merge module-shape YAML into `templates/STRUCTURE.md`. Do not duplicate `PRODUCT.md` domain text.
- **`TECH.md`** (`co-owned`; the `<!-- BEGIN STACK -->` … `<!-- END STACK -->` block is `agent-owned`): project-rule overrides only, or `None: repo defaults apply.` Fill the Stack block from `detected_stack` and the manifests.
- **`TECH_DEBT.md`** (`agent-owned`): if analyzer YAML has `tech_debt` items, create from template if missing and merge, skipping any item whose file and issue already have a row. Sort new rows by priority (`high`, `medium`, `low`). Do not create the file if empty.
- **`MEMORIES.md`** (`agent-owned`): collect `inferred_memories` and propose each one (`Confirm? (yes / no / adjust)`). If a memory's scope sits inside a unit that already has `FEATURE.md` or a unit `MEMORIES.md`, write it to that unit file. Otherwise write to `{docs_dir}/MEMORIES.md`. Preserve existing `confirmed` entries. Do not create an empty file.
- **Staleness check**: run 6c.
- **Promotion check** (`MEMORIES.md` into `TECH.md`, after 6c): for each `confirmed` memory of type `deliberate-deviation` or `preference`, count the units whose directory its `Scope` covers or whose files its `Evidence` cites. A memory that spans two or more units is a **promotion candidate**: the exception has become the pattern. Propose it, one at a time: `Promote M-NNN to a TECH.md project rule? (yes / no / adjust)`. On `yes`, show a diff that adds the rule under `## Project rules` in `TECH.md` (`co-owned`, so the contract in Step 6 applies), and removes the memory row once the rule is written. Never promote or remove without approval. Skip `business-rule`, `constraint`, and `gotcha`: they record facts, not choices, so they stay memories.

### 6c: Staleness check (both modes)

Check the rows that already existed in `MEMORIES.md`, `confirmed` and `inferred` alike. A full run checks the project file and every unit file. A scoped run checks the unit file, plus project rows whose `Scope` or `Evidence` reaches into the unit.

A row is a **stale candidate** when either is true, judged against the project root:

- its `Scope` is a path or glob that matches no file;
- its `Evidence` cites files and none of them exists.

A row with no path in either cell cannot be checked: keep it.

Propose each candidate on its own, showing the row and the missing path: `Remove stale M-NNN? (yes / no / adjust)`.

- `yes`: remove that row only.
- `no`: keep the row unchanged.
- `adjust`: update its `Scope`, `Evidence`, or text, for example after a file moved.

One answer covers one row. Without an answer, keep the row and list it under pending confirmations.

---

## Step 7: Summary

Print:
```
/project-docs complete

Mode: {full | scoped (--scope {scope_arg} → {unit_docs_dir})}
Docs: {docs_dir}  (inside the project repo, or outside it)

Files written:
  {created | updated | skipped}

Pending confirmations:
  {proposed memories, stale candidates, promotion candidates, or diffs awaiting approval}

Next steps:
  - Review the written files and adjust anything machine-generated.
  - Confirm or reject the proposed memories above.
  - {IF scoped: Run /project-docs without --scope if the project map is still missing.}
  - {IF full: Run /project-docs --scope <unit> to document a specific module or flow.}
```

Leave the changes **uncommitted** unless the user asks for a commit. A folder inside the repo travels with the project's normal commits, so the team reviews the docs in the same merge request as the code. A folder outside the repo is not in git; the user keeps it under their own version control.

---

## Flags

| Flag | Description |
|------|-------------|
| `--greenfield` | Skip brownfield analysis; gather requirements interactively |
| `--brownfield` | Force brownfield mode even for a fresh checkout |
| `--expand <flow>` | Write a full block for a flow currently listed as `indexed-only` |
| `--scope <path-or-slug>` | Feature or unit docs (`units/<dir>/FEATURE.md` or `flows/<slug>/FEATURE.md`). Refuses bare top-level layers |

---

## Boundaries

- Never write before the docs folder is `configured`. Never create the folder without the user's answer in Step 0.
- Never overwrite `human-owned` or `co-owned` files without showing a diff and getting approval.
- Never mark an inferred memory as `confirmed` without user approval.
- Never remove a memory row without approval for that row.
- Never fabricate business rules, file paths, or `file:line` citations. Use `[inferred]` or add to open questions.
- Never author an empty `MEMORIES.md` or `TECH_DEBT.md`.
- Never run `git commit`, `git push`, or `git fetch` for the docs. The user commits with the project.
- Dispatch analyzers in parallel when `scoped = false`.
- Never regenerate `STRUCTURE.md` or `TECH.md` in scoped mode.
- Never auto-write all `FEATURE.md` files during a full `/project-docs` run.
- Never document a bare top-level technical layer (`screens/`, `controllers/`, `services/`, `utils/`, …) as a feature.
- Never duplicate a `FEATURE.md` flow block into `PRODUCT.md`. Index with `documented-at <path>` instead.
