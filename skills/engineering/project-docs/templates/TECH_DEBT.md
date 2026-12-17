---
ownership: agent-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Tech Debt

> Created lazily: do not author an empty copy. Write this file only when analysis finds gaps or items are deferred.
> This file lives at `{docs_dir}/TECH_DEBT.md`. There is one ledger for the project, not per unit.
> Entries are added automatically. Delete a row only when a diff proves it is fixed, and list it in the report. Keep a row you cannot confirm.

## Active entries

| Date | File | Issue | Standard | Priority | Ticket |
|------|------|-------|----------|----------|--------|
| {{DATE}} | {{FILE:LINE}} | {{ISSUE}} | {{STANDARD}} | {{high\|medium\|low}} | - |

## Priority guide

| Priority | Meaning |
|----------|---------|
| high | Deprecated/EOL API, security risk, or blocking upgrade issue |
| medium | Standards or architecture gap: slows down future work |
| low | Style or minor quality issue: fix when touching the file anyway |
