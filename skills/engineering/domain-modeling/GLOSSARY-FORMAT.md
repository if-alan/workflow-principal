# Glossary Format (`## Glossary` in `PRODUCT.md` / `FEATURE.md`)

Glossary entries live inside `## Glossary` in `{docs_dir}/PRODUCT.md` (project-wide) or `{docs_dir}/units/<unit>/FEATURE.md` (unit-scoped).

## Structure

```md
## Glossary

**Order**:
{A one or two sentence description of the term}
_Avoid_: Purchase, transaction

**Invoice**:
A request for payment for an **Order**, sent to its **Customer** after delivery.
_Avoid_: Bill, payment request

**Customer**:
A person or organization that places an **Order**.
_Avoid_: Client, buyer, account
```

## Rules

- **Be opinionated.** When multiple words exist for the same concept, pick the best one and list the others under `_Avoid_`.
- **Keep definitions tight.** One or two sentences max. Define what it IS, not what it does.
- **Bold other glossary terms inside a definition.** When a definition mentions another term, write it as `**Order**`, and let the sentence around it say how the two relate.
- **Only include terms specific to this project's context.** General programming concepts (timeouts, error types, utility patterns) don't belong even if the project uses them extensively.
- **Group terms under subheadings** (`### ...`) when natural clusters emerge.
- **No implementation details.** `## Glossary` is a glossary and nothing else.

## Single vs multi-context repos

- **Single context (most repos):** Keep all terms in `{docs_dir}/PRODUCT.md` under `## Glossary`.
- **Multiple contexts:** Keep system-wide terms in `{docs_dir}/PRODUCT.md` (`## Glossary`) and unit-specific terms in `{docs_dir}/units/<unit>/FEATURE.md` (`## Glossary`), indexed from `PRODUCT.md`'s `## Flow index`.
