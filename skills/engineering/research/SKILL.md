---
name: research
description: "Investigate a question against high-trust primary sources and capture the findings as a cited Markdown file in {docs_dir}/research/. Use when the user wants a topic researched, docs or API facts gathered, or reading legwork delegated to a background agent."
---

Spin up a **background agent** to do the research, so you keep working while it reads. Start it with a fresh context window.

Its job:

1. Investigate the question against **primary sources** (official docs, source code, specs, first-party APIs), not a secondary write-up of them. Follow every claim back to the source that owns it.
2. Resolve `{docs_dir}` via `../project-docs/scripts/project-docs-dir.sh --write` (or `~/.agents/skills/project-docs/scripts/project-docs-dir.sh --write`). If `mode` is `unnamed` or `name-taken`, ask the user for the folder first (project-docs Step 0). Then write the findings to `{docs_dir}/research/<slug>.md`, citing each claim's source. Never pollute the target code repository.
3. Leave the `{docs_dir}` changes uncommitted when done. The user commits them with the project.
