## What it does

`project-docs` builds and maintains a structured documentation set for any codebase. The docs are ordinary files in one folder (`{docs_dir}`): `docs/` inside the project repository by default, or any other folder you choose, inside or outside the repo. On first use the agent asks which folder to use, and remembers the answer for that clone.

It writes three required project files (`PRODUCT.md`, `STRUCTURE.md`, `TECH.md`) and creates `MEMORIES.md` and `TECH_DEBT.md` lazily when there is something to record. With `--scope`, it writes unit-level `FEATURE.md` (and lazy unit `MEMORIES.md`) without regenerating project-wide structure or stack docs. It does not commit. A folder inside the repo travels with the project's normal commits and merge requests. A folder outside the repo is kept under your own version control.

## When to reach for it

- **Invocation mode.** Type `/project-docs`, or the agent reaches for it automatically when authoring, updating, or scoping project documentation.
- **Trigger boundary.** Reach for this when onboarding to a codebase or documenting a feature or module (`--scope <unit-or-slug>`). For interactive domain terminology sharpening during design, use [grill-with-docs](https://aihero.dev/skills-grill-with-docs) or [domain-modeling](https://aihero.dev/skills-domain-modeling).

## Prerequisites

- A git repository, so the folder choice can be remembered per clone.
- Agreement on the folder. On first use the agent asks: `docs/` by default, another folder name if `docs/` already exists, or a path outside the repo such as `~/Docs/my-app`. The choice is stored in the clone's `.git/config` (`project-docs.dir`), so it is not committed.

## Files and ownership

| File | Ownership | Purpose |
| --- | --- | --- |
| `PRODUCT.md` | `co-owned` | Domain overview, `## Glossary`, flow index, system flow, open questions |
| `STRUCTURE.md` | `co-owned` | Layout style, module boundaries, dependency rules, data flow |
| `TECH.md` | `co-owned` (`Stack` `agent-owned`) | Project rules and installed stack inventory |
| `MEMORIES.md` | `agent-owned` | Confirmed decisions (`M-NNN`) and deliberate deviations |
| `TECH_DEBT.md` | `agent-owned` | Project-wide ledger of outstanding debt; fixed rows are deleted |
| `units/<unit>/FEATURE.md` | `co-owned` | Unit-scoped domain, `## Glossary`, flows, and shape |

## Common questions

**Where do the domain glossary and architectural decisions go?**
Domain terms live in `## Glossary` inside `{docs_dir}/PRODUCT.md` (or `{docs_dir}/units/<unit>/FEATURE.md` for multi-context repos). Hard-to-reverse decisions live as `confirmed` `M-NNN` rows in `{docs_dir}/MEMORIES.md`.

**What happens to memories that no longer apply?**
On each run, the skill flags a row whose `Scope` matches no file, or whose cited `Evidence` files are all gone. It asks about one row at a time and removes it only on your yes. A rule that changed while its files stayed in place is not detected, so edit that row yourself.

**Can I change the folder later?**
Yes. Run `project-docs-dir.sh --set-dir <new-folder>` and move the files yourself. The old folder is left as it is.

## It's working if

- Every project doc sits in `{docs_dir}`. There are no duplicate copies in `docs/agents/` or `.scratch/`.
- `co-owned` files are never overwritten without showing a diff and getting approval.
- Every business rule in `PRODUCT.md` or `FEATURE.md` carries a `file:line` citation or `[inferred]` marker.

## Where it fits

`project-docs` is the **documentation foundation** under the engineering workflow. Run it unscoped for the project map, or with `--scope <unit>` for feature-scale `FEATURE.md`. When you are unsure which skill fits, [ask-workflow](https://aihero.dev/skills-ask-workflow) routes you.
