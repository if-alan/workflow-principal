---
name: setup-project
description: "Configure this repo for the engineering skills: resolve external {docs_dir}, set up its issue tracker, and configure triage label vocabulary. Run once before first use of the other engineering skills."
disable-model-invocation: true
---

# Setup Project

Scaffold the external per-repo configuration that the engineering skills assume, stored outside the target code repository in `{docs_dir}`:

- **External docs root (`{docs_dir}`)**: resolved via `project-docs-dir.sh` (`../project-docs/scripts/project-docs-dir.sh` or `~/.agents/skills/project-docs/scripts/project-docs-dir.sh`)
- **Issue tracker**: where issues live (GitHub, GitLab, or local markdown in `{docs_dir}/specs/<feature>/`)
- **Triage labels**: the strings used for the five canonical triage roles (when `triage` is installed)

This is a prompt-driven skill, not a deterministic script. Explore, present what you found, confirm with the user, then write to `{docs_dir}`. Never create or edit `CLAUDE.md` or `AGENTS.md` in the target repo.

## Process

### 1. Explore & resolve `{docs_dir}`

Look at the current repo to understand its starting state. Read whatever exists; don't assume:

- `git remote -v` and `.git/config`: is this a GitHub or GitLab repo? Which one?
- Run `bash "<project_docs_dir_sh>" --project "<project-root>" --read`:
  - If `mode=unconfigured` or `mode=missing`: ask the user which absolute folder should hold project docs on this machine. Once they answer, run `install-workflow-principal.sh --docs-root "<absolute-path>"` (if present at `../../../install-workflow-principal.sh` relative to the real skill directory) or `project-docs-dir.sh --set-root "<absolute-path>"`, then re-run `--read`.
  - If `mode=detached` or `mode=not-git`: **STOP** and explain why (a git branch is required).
  - If `mode=external`: note `docs_dir`, `state`, `project_branch`, and `default_branch`.
- Check `{docs_dir}/agents/issue-tracker.md` and `{docs_dir}/agents/triage-labels.md` (if `docs_dir` exists).
- Check the target repo for legacy in-repo files (`GLOSSARY.md`, `GLOSSARY-MAP.md`, `CONTEXT.md`, `CONTEXT-MAP.md`, `docs/agents/*`, `.scratch/*`). If any exist, offer to migrate them into `{docs_dir}` (`PRODUCT.md` `## Glossary`, `agents/`, `specs/`) and ask before removing any file from the target repo.
- Check if the `triage` skill is installed (a `triage` skill folder alongside this one, or `triage` in your available skills). This decides whether Section B runs at all.

### 2. Present findings and ask

Summarise what's present and what's missing. Then take the sections in order. One section, one answer, then the next.

Lead each section with the recommended answer so the user can accept it in a word. Give a one-line explainer only when the choice genuinely branches; skip Section B when `triage` isn't installed.

**Section A: Issue tracker.**

> Explainer: The "issue tracker" is where issues live for this repo. Skills like `to-tickets`, `triage`, and `to-spec` read from and write to it. They need to know whether to call `gh issue create`, write a markdown file under `{docs_dir}/specs/`, or follow some other workflow you describe.

Default posture: if a `git remote` points at GitHub, propose GitHub. If a `git remote` points at GitLab (`gitlab.com` or a self-hosted host), propose GitLab. Otherwise (or if the user prefers), offer:

- **GitHub**: issues live in the repo's GitHub Issues (uses the `gh` CLI)
- **GitLab**: issues live in the repo's GitLab Issues (uses the [`glab`](https://gitlab.com/gitlab-org/cli) CLI)
- **Local markdown**: issues live as files under `{docs_dir}/specs/<feature>/` (good for solo projects or repos without a remote)
- **Other** (Jira, Linear, etc.): ask the user to describe the workflow in one paragraph; the skill will record it as freeform prose

Record the choice in `{docs_dir}/agents/issue-tracker.md`. The GitHub and GitLab templates carry a "PRs as a request surface" flag, defaulted **off**. Leave it off: a user who wants external PRs in the triage queue can flip the flag in the file later.

A GitHub or GitLab tracker needs a reachable repo. When the user picks one and no `git remote` points at that host, get the repo URL from them and wire it up (`git init` if needed, `git remote add origin <url>`) before going further. Done when `gh repo view` / `glab repo view` prints the project from inside this directory; if it can't, stop and tell the user what's missing.

**Section B: Triage label vocabulary.** Skip this section entirely if the `triage` skill isn't installed, since an uninstalled skill needs no labels.

If it is installed, ask exactly one question:

> Do you want to keep the default triage labels? (recommended: **yes**)

The defaults are the five canonical roles, each label string equal to its name: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. On **yes**, write them as-is. Only if the user says no, usually because their tracker already uses other names (e.g. `bug:triage` for `needs-triage`), collect the overrides so `triage` applies existing labels instead of creating duplicates.

### 3. Confirm and write to `{docs_dir}`

Show the user a draft of `{docs_dir}/agents/issue-tracker.md` and `{docs_dir}/agents/triage-labels.md` (the last only when `triage` is installed). Let them edit before writing.

Before writing, run `bash "<project_docs_dir_sh>" --project "<project-root>" --write`:
- If `state=no-repo`: ask the user before running `--init` (explain that it creates a bare git repo and one `.gitattributes` commit on `<default_branch>`). On yes, run `--init`, then `--write` if not on `<default_branch>`.

Write the files using the seed templates in this skill folder:
- [issue-tracker-github.md](./issue-tracker-github.md): GitHub issue tracker
- [issue-tracker-gitlab.md](./issue-tracker-gitlab.md): GitLab issue tracker
- [issue-tracker-local.md](./issue-tracker-local.md): local-markdown issue tracker (`{docs_dir}/specs/`)
- [triage-labels.md](./triage-labels.md): label mapping (only if `triage` is installed)

For "other" issue trackers, write `{docs_dir}/agents/issue-tracker.md` from scratch using the user's description.

When Section B ran on GitHub or GitLab, create each configured label the tracker lacks (`gh label create` / `glab label create`).

### 4. Commit `{docs_dir}` and finish

Inside `{docs_dir}`, stage only the files written by this run, commit with subject `docs: <YYYY-MM-DD>` and a one-line body naming the files. If `PROJECT_DOCS_AUTO_PUBLISH=0`, show `git status --short` and ask before committing; otherwise commit and push (`git push origin <branch>`, no `-u`, no `--force`, no `git fetch`) only if `git -C "{docs_dir}" remote get-url origin >/dev/null 2>&1` succeeds.

Tell the user the setup is complete and that `/project-docs` can be run anytime to generate `PRODUCT.md`, `STRUCTURE.md`, and `TECH.md` in `{docs_dir}`.
