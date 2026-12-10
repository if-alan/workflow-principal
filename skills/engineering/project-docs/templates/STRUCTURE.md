---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /project-docs
---

# Structure

> Question: What shape is this codebase?
> Audience: New contributors, code reviewers, and agents during planning and implementation.
> Update trigger: Any structural change: new module/package, new entry point, or change to layer boundaries.
> Product domain and journeys live in `{docs_dir}/PRODUCT.md`. Do not duplicate them here.
> Unit journeys may live in `{docs_dir}/units/<unit>/FEATURE.md` or `{docs_dir}/flows/<slug>/FEATURE.md`. Do not copy those flow blocks here.

## Layout style

<!-- Describe the dominant layout (e.g., Feature-first, Layer-first, Clean Architecture, Hexagonal, Modular Monolith, Monorepo). -->

{{LAYOUT_STYLE}}

## Module / directory map

<!-- For brownfield: derived from actual directory scan. -->
<!-- For greenfield: prescriptive target layout. -->

```
{{DIRECTORY_TREE}}
```

## Layer or module boundaries

<!-- Describe what each top-level directory, package, or feature module is responsible for. -->
<!-- One line per entry. E.g. "internal/orders/: order lifecycle, pricing rules, persistence" -->

| Path | Responsibility |
|------|---------------|
| {{PATH}} | {{RESPONSIBILITY}} |

## Dependency rules

<!-- What imports/depends on what? What is forbidden? -->

- Allowed: `{{allowed dependency direction}}`
- Forbidden: `{{forbidden dependency pattern}}`

## Entry points & routing topology

<!-- How are requests, commands, UI routes, or events dispatched? -->
<!-- Show the top-level tree; no need to list every leaf handler or screen. -->

```
{{ENTRY_POINT_TREE}}
```

## State & persistence ownership

| Concern | Mechanism / Owner | Location | Notes |
|---------|-------------------|----------|-------|
| Primary persistence | {{DB_OR_STORAGE}} | {{PATH}} | {{NOTES}} |
| Cache / ephemeral state | {{CACHE_OR_STORE}} | {{PATH}} | {{NOTES}} |
| Configuration / secrets | {{CONFIG_MECHANISM}} | {{PATH}} | {{NOTES}} |

## Data flow

<!-- Describe the path a request or event takes from entry point to persistence/output and back. -->
<!-- E.g.: HTTP handler → service/use-case → repository → DB → DTO/response -->

{{DATA_FLOW_DESCRIPTION}}

## Key external dependencies

<!-- List external services (auth provider, message broker, database, third-party APIs) and how the project talks to them. -->

| Service | SDK / client | Notes |
|---------|--------------|-------|
| {{SERVICE}} | {{LIBRARY}} | {{NOTES}} |
