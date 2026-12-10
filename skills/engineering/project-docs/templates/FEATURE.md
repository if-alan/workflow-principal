---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Feature: {{UNIT_NAME}}

> Question: What does this unit serve, and which journeys live here?
> Audience: Engineers, QA, and agents working on this unit.
> Written by: `/project-docs --scope {{SCOPE_ARG}}`
> App map: `{docs_dir}/PRODUCT.md` indexes this file. Do not copy project-wide domain or stack inventory here.
> Honesty rule: Every business-rule claim carries a `file:line` citation. Inferred behaviour is marked `[inferred]`. Intent not evidenced in code goes to Open Questions.

## Domain

<!-- One paragraph. What does this unit do? Who uses or calls it? What is the core outcome? -->

{{UNIT_DOMAIN_OVERVIEW}}

## Glossary

<!-- Canonical domain terms specific to this unit. Define what each term IS in 1-2 sentences, bolding other glossary terms. List rejected synonyms under _Avoid_. No implementation details. -->

**{{TERM}}**:
{{DEFINITION}}
_Avoid_: {{SYNONYMS}}

## Flow index

| Flow | Business outcome | Entry point | Key API(s) / Interfaces | Status |
|------|-----------------|-------------|-------------------------|--------|
| {{FLOW_NAME}} | {{OUTCOME}} | {{ENTRY_POINT}} | {{INTERFACES}} | documented |

> Status values: `documented` (has a block below), `partial` (block below is incomplete), `indexed-only` (no block yet).

## Unit flow

<!-- Unit-level mermaid only. Project-wide topology lives in {docs_dir}/PRODUCT.md. -->

```mermaid
flowchart LR
  A[{{ENTRY}}] --> B[{{STEP_OR_MODULE}}]
```

---

## Flow: {{FLOW_NAME}}

**Purpose:** {{PURPOSE}}

**Happy path:**

1. Caller/User {{ACTION}} at `{{file:line}}`
2. System invokes `{{HANDLER_OR_SERVICE}}` via `{{file:line}}`
3. On success: {{RESULT}} → outputs/transitions to `{{NEXT_STATE}}`

**Business rules:**
- {{RULE}} (`{{file:line}}`)
- [inferred] {{INFERRED_RULE}} (`{{file:line}}`)

**Error paths:**
- {{ERROR_CONDITION}} → {{HANDLING}} (`{{file:line}}`)

**External dependencies:** {{EXTERNAL_SERVICES}}

---
<!-- Repeat the above block for each documented flow in this unit. -->
<!-- Flows with status indexed-only do not have a block; they live in the index table only. -->

## Shape

<!-- Directory tree of this unit only. -->

```
{{UNIT_DIRECTORY_TREE}}
```

## Dependency rules

<!-- What this unit may import/call, and what is forbidden. -->

- Allowed: `{{allowed import}}`
- Forbidden: `{{forbidden import}}`

## Open questions

<!-- Business intent that could not be determined from code. Never record these as facts. -->

| Question | File | Found during |
|----------|------|-------------|
| - | - | - |
