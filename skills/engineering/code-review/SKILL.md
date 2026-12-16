---
name: code-review
description: "Review the changes since a fixed point (commit, branch, tag, or merge-base) along two axes: Standards (does the code follow this repo's documented coding standards?) and Spec (does the code match what the originating issue/spec asked for?). Runs both reviews in parallel sub-agents and reports them side by side. Use when the user wants to review a branch, a PR, work-in-progress changes, or asks to \"review since X\"."
---

Two-axis review of the changes since a fixed point the user supplies:

- **Standards**: does the code conform to this repo's documented coding standards?
- **Spec**: does the code faithfully implement the originating issue / spec?

Both axes run as **parallel sub-agents** so they don't pollute each other's context, then this skill aggregates their findings. Start every sub-agent with a fresh context window.

Resolve `{docs_dir}` via `../project-docs/scripts/project-docs-dir.sh --read` (or `~/.agents/skills/project-docs/scripts/project-docs-dir.sh --read`; proceed silently if `mode` is not `configured`). If tracker lookup is needed and `{docs_dir}/agents/issue-tracker.md` is missing, tell the user to run `/setup-project`.

## Process

### 1. Pin the fixed point

Whatever the user said is the fixed point (a commit SHA, branch name, tag, `main`, `HEAD~5`, etc.). If they didn't specify one, ask for it.

The diff is `git diff --merge-base <fixed-point>` plus the untracked files (`git ls-files --others --exclude-standard`). List the commits with `git log <fixed-point>..HEAD --oneline`.

Before going further, confirm the fixed point resolves (`git rev-parse <fixed-point>`) and the diff is non-empty. A bad ref or empty diff should fail here, not inside two parallel sub-agents.

### 2. Identify the spec source

Look for the originating spec, in this order:

1. Issue references in the commit messages (`#123`, `Closes #45`, GitLab `!67`, etc.), fetched via the workflow in the tracker doc.
2. A path the user passed as an argument.
3. A spec file under `{docs_dir}/specs/<slug>/spec.md`, or a fallback spec under `docs/`, `specs/` matching the branch name or feature.
4. If nothing is found, ask the user where the spec is. If they say there isn't one, the **Spec** sub-agent will skip and report "no spec available".

### 3. Identify the standards sources

Search `{docs_dir}/TECH.md` (`## Project rules`), `{docs_dir}/STRUCTURE.md` (`## Dependency rules`), and `confirmed` entries in `{docs_dir}/MEMORIES.md` (plus any relevant unit `MEMORIES.md`), alongside authoritative target-repo files (`AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `.cursor/rules/**`, `.claude/rules/**`, and legacy `CODING_STANDARDS.md` if present).

A `confirmed` memory works both ways. It is a rule: a diff that breaks it is a finding. It is also an exception: a finding it covers (the file is in its `Scope` and the `Memory` text allows the pattern) is intentional, so it is not reported. `inferred` memories do neither. Pass the `confirmed` rows (id, scope, memory) whose `Scope` touches the diff to the Standards sub-agent in step 4.

Also read `{docs_dir}/TECH_DEBT.md` if it exists. A row there is a finding the user already deferred. Pass the rows (file + issue) to the Standards sub-agent in step 4 so it does not report them again.

On top of whatever the repo documents, the Standards axis always carries the **smell baseline** below: a fixed set of Fowler code smells (_Refactoring_, ch.3) that applies even when a repo documents nothing. Two rules bind it:

- **The repo overrides.** A documented repo standard always wins; where it endorses something the baseline would flag, suppress the smell.
- **Always a judgement call.** Each smell is a labelled heuristic ("possible Feature Envy"), never a hard violation. Like any standard here, skip anything tooling already enforces.

Each smell reads *what it is* → *how to fix*; match it against the diff:

- **Mysterious Name**: a function, variable, or type whose name doesn't reveal what it does or holds. → rename it; if no honest name comes, the design's murky.
- **Duplicated Code**: the same logic shape appears in more than one hunk or file in the change. → extract the shared shape, call it from both.
- **Feature Envy**: a method that reaches into another object's data more than its own. → move the method onto the data it envies.
- **Data Clumps**: the same few fields or params keep travelling together (a type wanting to be born). → bundle them into one type, pass that.
- **Primitive Obsession**: a primitive or string standing in for a domain concept that deserves its own type. → give the concept its own small type.
- **Repeated Switches**: the same `switch`/`if`-cascade on the same type recurs across the change. → replace with polymorphism, or one map both sites share.
- **Shotgun Surgery**: one logical change forces scattered edits across many files in the diff. → gather what changes together into one module.
- **Divergent Change**: one file or module is edited for several unrelated reasons. → split so each module changes for one reason.
- **Speculative Generality**: abstraction, parameters, or hooks added for needs the spec doesn't have. → delete it; inline back until a real need shows.
- **Message Chains**: long `a.b().c().d()` navigation the caller shouldn't depend on. → hide the walk behind one method on the first object.
- **Middle Man**: a class or function that mostly just delegates onward. → cut it, call the real target direct.
- **Refused Bequest**: a subclass or implementer that ignores or overrides most of what it inherits. → drop the inheritance, use composition.

### 4. Spawn both sub-agents in parallel

Issue both sub-agent calls together, in the foreground, and aggregate the reports they return.

**Standards sub-agent prompt** should include:

- Both diff commands and the commit list.
- The list of standards-source files you found in step 3, **plus the smell baseline from step 3** pasted in full (the sub-agent has no other access to it).
- The `confirmed` memory rows and the `TECH_DEBT.md` rows from step 3, or "none" for each.
- The brief: "Report, per file/hunk where relevant, (a) every place the diff violates a documented standard: cite the standard (file + the rule); and (b) any baseline smell you spot: name it and quote the hunk. Distinguish hard violations from judgement calls: documented-standard breaches can be hard, but baseline smells are always judgement calls, and a documented repo standard overrides the baseline. Skip anything tooling enforces. A diff that breaks a `confirmed` memory is a hard violation: cite its id. Skip any finding that a `confirmed` memory covers (file in its scope, pattern allowed by its text) or that matches a `TECH_DEBT.md` row (same file and issue). End with one line: the memory ids that covered a finding, and the count of known debt items skipped. Under 400 words."

**Spec sub-agent prompt** should include:

- Both diff commands and the commit list.
- The path or fetched contents of the spec.
- The brief: "Report: (a) requirements the spec asked for that are missing or partial; (b) behaviour in the diff that wasn't asked for (scope creep); (c) requirements that look implemented but where the implementation looks wrong. Quote the spec line for each finding. Under 400 words."

If the spec is missing, skip the Spec sub-agent and note this in the final report.

### 5. Aggregate

Present the two reports under `## Standards` and `## Spec` headings, verbatim or lightly cleaned, with the Standards findings numbered so step 6 can refer to them. Do **not** merge or rerank findings, because the two axes are deliberately separate (see _Why two axes_).

End with a one-line summary: total findings per axis, and the worst issue _within each axis_ (if any). Don't pick a single winner across axes: that's the reranking the separation exists to prevent.

### 6. Defer to TECH_DEBT.md

This is what stops the review→fix→review loop: a finding the user defers is written down once and never reported again.

Ask once: "Defer any Standards findings to `TECH_DEBT.md`? (list numbers / none)". Offer only Standards findings tied to a file. Spec gaps are not tech debt, so never offer them. Wait for the answer, and do not write without it.

For each deferred finding:

1. Run `project-docs-dir.sh --write` (same script as `--read`). If it exits 2 (no docs folder agreed), keep the rows in the report only and skip the rest.
2. If `{docs_dir}/TECH_DEBT.md` does not exist, create it from `project-docs/templates/TECH_DEBT.md`. If the table still has the placeholder row, replace it rather than appending beside it.
3. Skip it if a row for the same file and issue already exists.
4. Append one row in the file's existing column layout. `Standard` is the rule file or smell name. `Priority`: `medium` for a documented-standard breach, `low` for a smell or style issue.

Leave the file uncommitted and list it in the report so the user commits it with the code.

On a later run, a deferred finding appears only in the skipped line ("N known debt items skipped"). Treat a pass as a list of leads: fix or defer what it reports, then stop. Do not re-run until it comes back clean.

## Why two axes

A change can pass one axis and fail the other:

- Code that follows every standard but implements the wrong thing → **Standards pass, Spec fail.**
- Code that does exactly what the issue asked but breaks the project's conventions → **Spec pass, Standards fail.**

Reporting them separately stops one axis from masking the other.
