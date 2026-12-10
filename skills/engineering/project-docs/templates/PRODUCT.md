---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Product

> Question: What does this project serve, and which user or system journeys matter?
> Audience: Engineers, QA, and product. This is the human-readable map of the domain.
> Update trigger: New workflow/journey, changed entry point, or newly discovered flow during brownfield analysis.
> Honesty rule: Every business-rule claim carries a `file:line` citation. Inferred behaviour is marked `[inferred]`. Intent not evidenced in code goes to Open Questions.

## Domain overview

<!-- One paragraph. What does the project do? Who are the primary users or consumers? What is the core outcome? -->

{{DOMAIN_OVERVIEW}}

## Glossary

<!-- Canonical domain terms specific to this context. Define what each term IS in 1-2 sentences, bolding other glossary terms. List rejected synonyms under _Avoid_. No implementation details. -->

**{{TERM}}**:
{{DEFINITION}}
_Avoid_: {{SYNONYMS}}

## Flow index

| Flow | Business outcome | Entry point | Modules | Key API(s) / Interfaces | Status |
|------|-----------------|-------------|---------|-------------------------|--------|
| {{FLOW_NAME}} | {{OUTCOME}} | {{ENTRY_POINT}} | {{MODULES}} | {{INTERFACES}} | documented |

> Status values: `documented` (has a block below), `partial` (block below is incomplete), `indexed-only` (no block yet), `documented-at <path>` (journey lives in that unit `FEATURE.md`; do not also write a block here).
> `/project-docs` asks which `indexed-only` flows to expand if the index exceeds 15 rows. Do not expand a flow whose status is `documented-at <path>`: use `/project-docs --scope` on that unit instead.
> Full `/project-docs` (no `--scope`) never auto-creates `FEATURE.md` files. `/project-docs --scope` writes `FEATURE.md` under `{docs_dir}/units/` or `{docs_dir}/flows/` and sets status to `documented-at <path>`. `<path>` is relative to `{docs_dir}`.

## System flow overview

<!-- One system-level mermaid diagram showing how the primary flows or entry points connect. -->
<!-- Keep it at module/domain level; individual functions or leaf screens are details. -->

```mermaid
flowchart LR
  A["{{ENTRY}}"] -->|{{TRIGGER}}| B["{{CORE_MODULE}}"]
  B --> C["{{DOWNSTREAM_OR_OUTPUT}}"]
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
<!-- Repeat the above block for each documented flow. -->
<!-- Flows with status indexed-only do not have a block; they live in the index table only. -->
<!-- Flows with status documented-at <path> do not have a block here; the block lives in that FEATURE.md. -->

## Open questions

<!-- Business intent that could not be determined from code. Never record these as facts. -->
<!-- Format: "What is the expected behaviour when X happens?" - file:line (where the ambiguity is) -->

| Question | File | Found during |
|----------|------|-------------|
| - | - | - |
