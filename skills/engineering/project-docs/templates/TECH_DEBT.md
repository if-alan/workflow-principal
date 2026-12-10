---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Tech Debt

> Created lazily: do not author an empty copy. Write this file only when analysis finds gaps or items are deferred.
> This file lives at `{docs_dir}/TECH_DEBT.md` for the current project branch. There is one ledger per branch, not per unit.
> Ids (`TD-NNNN`) are a sequence in this file on this branch. `/project-docs --merge` gives a colliding source-branch row the next free id.
> Entries are added automatically. Do not remove entries manually: resolve them via a ticket and mark `status: resolved`.

## Active entries

| ID | Date | File | Issue | Standard | Priority | Status | Ticket |
|----|------|------|-------|----------|----------|--------|--------|
| TD-0001 | {{DATE}} | {{FILE:LINE}} | {{ISSUE}} | {{STANDARD}} | {{high\|medium\|low}} | open | - |

## Priority guide

| Priority | Meaning |
|----------|---------|
| high | Deprecated/EOL API, security risk, or blocking upgrade issue |
| medium | Standards or architecture gap: slows down future work |
| low | Style or minor quality issue: fix when touching the file anyway |

## Resolved entries

| ID | Date resolved | PR / commit | Notes |
|----|--------------|-------------|-------|
| - | - |: | - |
