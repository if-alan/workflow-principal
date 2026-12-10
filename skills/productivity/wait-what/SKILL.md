---
name: wait-what
description: "Stop. That last message did not land: re-pitch it."
disable-model-invocation: true
---

Wait, I don't understand where you've got to here. Re-pitch that: give me a little bit of context, talk in ASD-STE100 Simplified Technical English, and if `{docs_dir}` exists (`../project-docs/scripts/project-docs-dir.sh --read` or `~/.agents/skills/project-docs/scripts/project-docs-dir.sh --read`, proceeding silently if absent), use the ubiquitous language from `{docs_dir}/PRODUCT.md` (`## Glossary`) and any relevant `{docs_dir}/units/<unit>/FEATURE.md` (`## Glossary`).
