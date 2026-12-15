---
name: domain-modeling
description: "Build and sharpen a project's domain model. Use when discussing codebase terminology, writing or editing ## Glossary in PRODUCT.md or FEATURE.md, or recording confirmed decisions in MEMORIES.md."
---

# Domain Modeling

Actively build and sharpen the project's domain model as you design. This is the *active* discipline: challenging terms, inventing edge-case scenarios, and writing the glossary and decisions down in `{docs_dir}` the moment they crystallise. (Merely *reading* `## Glossary` in `{docs_dir}/PRODUCT.md` for vocabulary is not this skill: that's a one-line habit any skill can do. This skill is for when you're changing the model, not just consuming it.)

## Resolving `{docs_dir}`

All domain docs live in `{docs_dir}`, a folder inside the project repo. Resolve it via `project-docs-dir.sh` (`../project-docs/scripts/project-docs-dir.sh` or `~/.agents/skills/project-docs/scripts/project-docs-dir.sh`):

1. When reading: run `bash "<project_docs_dir_sh>" --project "<project-root>" --read`. If `mode` is `unnamed`, `name-taken`, or `not-git`, proceed without project docs until the user agrees on a folder.
2. Before the first write: run `bash "<project_docs_dir_sh>" --project "<project-root>" --write`.
   - If `mode` is `unnamed` or `name-taken`, ask the user for the folder (project-docs Step 0), run `--set-dir <name>`, then re-run `--write`.

## File structure inside `{docs_dir}`

- **Glossary (project-wide)**: `## Glossary` inside `{docs_dir}/PRODUCT.md`. If `PRODUCT.md` does not exist yet when the first term is resolved, create it lazily from `../project-docs/templates/PRODUCT.md`.
- **Glossary (unit/bounded-context)**: `## Glossary` inside `{docs_dir}/units/<unit>/FEATURE.md` (or `{docs_dir}/flows/<slug>/FEATURE.md`) when the repo has multiple bounded contexts and the term belongs to a specific unit.
- **Decisions**: `confirmed` `M-NNN` rows in `{docs_dir}/MEMORIES.md` (or `{docs_dir}/units/<unit>/MEMORIES.md` when unit-scoped), created lazily from `../project-docs/templates/MEMORIES.md` when the first decision is recorded. Place longer architectural boundary details or rule rationales in `{docs_dir}/STRUCTURE.md` or `{docs_dir}/TECH.md`.

Never create `GLOSSARY.md`, `GLOSSARY-MAP.md`, or `docs/adr/` inside the target code repository.

## During the session

### Challenge against the glossary

When the user uses a term that conflicts with the existing language in `## Glossary` (`{docs_dir}/PRODUCT.md` or unit `FEATURE.md`), call it out immediately. "Your glossary defines 'cancellation' as X, but you seem to mean Y. Which is it?"

### Sharpen fuzzy language

When the user uses vague or overloaded terms, propose a precise canonical term. "You're saying 'account': do you mean the Customer or the User? Those are different things."

### Discuss concrete scenarios

When domain relationships are being discussed, stress-test them with specific scenarios. Invent scenarios that probe edge cases and force the user to be precise about the boundaries between concepts.

### Cross-reference with code

When the user states how something works, check whether the code agrees. If you find a contradiction, surface it: "Your code cancels entire Orders, but you just said partial cancellation is possible. Which is right?"

### Update `## Glossary` inline

When a term is resolved, update `## Glossary` in `{docs_dir}/PRODUCT.md` (or `{docs_dir}/units/<unit>/FEATURE.md`) right there. User-agreed terms in dialogue count as approval to add or update `## Glossary` entries; still show a diff and ask approval before altering existing non-glossary prose in `co-owned` sections. Use the format in [GLOSSARY-FORMAT.md](./GLOSSARY-FORMAT.md).

`## Glossary` must be totally devoid of implementation details. Do not treat it as a spec, a scratch pad, or a repository for implementation decisions.

### Offer decisions (`MEMORIES.md`) sparingly

Only offer to record a `confirmed` `M-NNN` row in `{docs_dir}/MEMORIES.md` (or unit `MEMORIES.md`) when all three are true:

1. **Hard to reverse**: the cost of changing your mind later is meaningful
2. **Surprising without context**: a future reader will wonder "why did they do it this way?"
3. **The result of a real trade-off**: there were genuine alternatives and you picked one for specific reasons

If any of the three is missing, skip it. Use the format in [DECISION-FORMAT.md](./DECISION-FORMAT.md).

## Commit `{docs_dir}` at session end

Do not commit after every individual inline edit. At the end of the session or skill, leave the `{docs_dir}` changes uncommitted and list the files touched. The user commits them with the project.
