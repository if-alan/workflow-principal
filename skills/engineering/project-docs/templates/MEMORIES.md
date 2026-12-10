---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Memories

> Durable facts and intentional choices that future changes must remember across sessions.
> This file lives at `{docs_dir}/MEMORIES.md` (project) or `{docs_dir}/units/<unit>/MEMORIES.md` or `{docs_dir}/flows/<slug>/MEMORIES.md`.
> `{docs_dir}` is the worktree for the current project branch, outside the project repo.
> Ids (`M-NNN`) are a sequence in this file on this branch. `/project-docs --merge` renumbers a collision with another branch.
> `confirmed` entries are ground truth: never re-flag them as issues.
> `inferred` entries are agent proposals: `/project-docs` must get user approval before marking them `confirmed`.
>
> Created lazily: do not author an empty copy. Create this file on the first confirmed or inferred entry.
> Cap: ~200 characters per `memory` cell. Longer context belongs in `PRODUCT.md`, `STRUCTURE.md`, `TECH.md`, or the unit `FEATURE.md`.

## Memory table

| ID | Date | Scope | Type | Status | Memory | Evidence |
|----|------|-------|------|--------|--------|----------|
| - | - |: | - |: | - |: |

## Type guide

| Type | When to use |
|------|------------|
| `deliberate-deviation` | Intentional departure from `{docs_dir}/TECH.md` or repo standards |
| `business-rule` | A constraint imposed by the business that looks surprising but is correct |
| `constraint` | A technical or legal limitation that restricts normal patterns |
| `preference` | A team preference that differs from the general standard |
| `gotcha` | A known trap in this codebase that future contributors should not fall into |

## Status guide

| Status | Meaning |
|--------|---------|
| `confirmed` | User approved this memory; treat as ground truth |
| `inferred` | Agent proposal; not yet confirmed; surface it but do not treat as confirmed |
