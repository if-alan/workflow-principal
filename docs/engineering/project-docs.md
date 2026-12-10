## What it does

`project-docs` builds and maintains a structured, branch-isolated documentation set for any codebase in an external bare-git worktree repository (`{docs_dir}`). It never writes agent-managed documentation into the target code repository.

It writes three required project files (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`) and creates `MEMORIES.md` and `TECH_DEBT.md` lazily when there is something to record. With `--scope`, it writes unit-level `FEATURE.md` (and lazy unit `MEMORIES.md`) without regenerating project-wide structure or stack docs.

## When to reach for it

- **Invocation mode.** Type `/project-docs`, or the agent reaches for it automatically when authoring, updating, scoping, or merging project documentation.
- **Trigger boundary.** Reach for this when onboarding to a codebase, documenting a feature or module (`--scope <unit-or-slug>`), or merging branch docs (`--merge <branch>`). For interactive domain terminology sharpening during design, use [grill-with-docs](https://aihero.dev/skills-grill-with-docs) or [domain-modeling](https://aihero.dev/skills-domain-modeling).

## Prerequisites

- A git repository on a named branch (detached HEAD is blocked).
- A configured `<docs-root>` folder on the machine (set via `install-workflow-principal.sh --docs-root <path>` or `project-docs-dir.sh --set-root <path>`).

## External per-branch worktrees and ownership

Each project gets one bare git repo under `<docs-root>/<project_key>/` with one worktree per branch, so switching branches in the code repo never switches branches in `{docs_dir}`.

| File | Ownership | Purpose |
| --- | --- | --- |
| `PRODUCT.md` | `co-owned` | Domain overview, `## Glossary`, flow index, system flow, open questions |
| `STRUCTURE.md` | `co-owned` | Layout style, module boundaries, dependency rules, data flow |
| `TECH.md` | `co-owned` (`Stack` `agent-owned`) | Project rules and installed stack inventory |
| `MEMORIES.md` | `agent-owned` | Confirmed decisions (`M-NNN`) and deliberate deviations |
| `TECH_DEBT.md` | `agent-owned` | Project-wide active and resolved debt ledger (`TD-NNNN`) |
| `units/<unit>/FEATURE.md` | `co-owned` | Unit-scoped domain, `## Glossary`, flows, and shape |

## Common questions

**Where do the domain glossary and architectural decisions go?**
Domain terms live in `## Glossary` inside `{docs_dir}/PRODUCT.md` (or `{docs_dir}/units/<unit>/FEATURE.md` for multi-context repos). Hard-to-reverse decisions live as `confirmed` `M-NNN` rows in `{docs_dir}/MEMORIES.md`.

## It's working if

- Your target code repository stays completely free of agent-generated docs, `GLOSSARY.md`, `docs/adr/`, `.scratch/`, and `docs/agents/`.
- `co-owned` files are never overwritten without showing a diff and getting approval.
- Every business rule in `PRODUCT.md` or `FEATURE.md` carries a `file:line` citation or `[inferred]` marker.

## Where it fits

`project-docs` is the **documentation foundation** under the engineering workflow. Run it unscoped for the project map, with `--scope <unit>` for feature-scale `FEATURE.md`, or with `--merge <branch>` when landing a branch. When you are unsure which skill fits, [ask-workflow](https://aihero.dev/skills-ask-workflow) routes you.
