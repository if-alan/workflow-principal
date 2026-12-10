# Decision Format (`MEMORIES.md` + `STRUCTURE.md` / `TECH.md`)

Hard-to-reverse architectural and domain decisions are recorded as `confirmed` `M-NNN` rows in `{docs_dir}/MEMORIES.md` (or `{docs_dir}/units/<unit>/MEMORIES.md` when scoped to a unit), created lazily from `../project-docs/templates/MEMORIES.md` when the first decision is needed.

## Row Format

```md
| M-001 | 2026-12-11 | src/orders/** | deliberate-deviation | confirmed | Write model is event-sourced; read model projects into Postgres because auditability outweighs query simplicity. | User decision (session) |
```

- **ID**: sequential `M-NNN` in that file on the current branch.
- **Type**: `deliberate-deviation`, `business-rule`, `constraint`, `preference`, or `gotcha`.
- **Status**: `confirmed` (user-agreed in dialogue).
- **Memory**: single-line summary (~200 chars max, no newlines so `merge=union` stays clean).
- **Longer context**: if a decision needs module boundary diagrams or rule details, put them in `{docs_dir}/STRUCTURE.md` (`## Dependency rules`, `## State & persistence ownership`) or `{docs_dir}/TECH.md` (`## Project rules`) and reference that file in `Evidence`.

## When a decision changes

When the code or architecture moves on from an earlier decision, update or replace the `M-NNN` row (or mark it superseded in `Evidence` and add the new `M-NNN` row) and update `STRUCTURE.md` / `TECH.md` if affected.

## When to offer a decision entry

All three of these must be true:

1. **Hard to reverse**: the cost of changing your mind later is meaningful
2. **Surprising without context**: a future reader will look at the code and wonder "why on earth did they do it this way?"
3. **The result of a real trade-off**: there were genuine alternatives and you picked one for specific reasons

If any of the three is missing, skip it: easily-reversed choices will just be reversed, unsurprising ones need no explanation, and obvious choices have no trade-off to record.
