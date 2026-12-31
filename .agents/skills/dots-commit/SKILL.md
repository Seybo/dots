---
name: dots-commit
description: Prepare focused commits for the active dotfiles repo from STOW_DIR and its nested dev-environment references repo. Runs dots-check, reviews repo fit, presents focused commit groups, waits for approval, then creates the approved commits in the correct repository.
---

# Dots Commit

Prepare focused commits for `$STOW_DIR` and its nested `$STOW_DIR/refs/dev-env` repository, show them, wait for approval, then create the approved commits.

This shared skill lives in `.dots` at `.agents/skills/dots-commit`.

## Invocation

There is exactly one command-style invocation for this skill:

- `/skill:dots-commit`

In pi, when the user types `/skill:dots-commit`, the agent may receive this `SKILL.md` content as a `<skill name="dots-commit" ...>` block instead of seeing the raw slash command in the conversation. **That skill block means the skill was invoked.**

Do not ask the user to invoke it again. Treat the invocation and/or received skill block as an execution request.

## Hard rules

- Require `MACHINE_NAME` (`squirrel` or `oma`) and `STOW_DIR`; stop if either is missing, the machine name is unknown, or the path is not a Git repository.
- Require `STOW_DIR=$HOME/.dots` on `squirrel` and `STOW_DIR=$HOME/.omadots` on `oma`; stop if they do not match.
- Treat `$STOW_DIR` and `$STOW_DIR/refs/dev-env` as separate Git repositories. Never combine their paths in one commit.
- When `MACHINE_NAME=oma`, never mutate `$HOME/.dots`; it is a pull-only shared source.
- Prepare and present commit groups first; wait for explicit user approval before staging or committing.
- Do not mutate git history, branches, tags, stashes, remotes, or commit state before approval.
- After approval, stage and commit only the approved paths and groups in their stated repository.
- If `dots-check` reports any finding in either repository, inspect the reported source context, then stop before proposing commits. Ask whether each finding should be fixed or explicitly ignored.
- When a `high_entropy` finding is clearly an ordinary filesystem path rather than a secret, label it as a likely false positive and recommend explicitly ignoring that finding. Never ignore it automatically.
- After approved commits, run `dots-check` again for every commit created in each repository and verify that every finding is expected.

## Workflow

1. **Resolve repositories and status**
   - Use these repositories:
     ```text
     dots: $STOW_DIR
     refs: $STOW_DIR/refs/dev-env
     ```
   - Record each starting commit before any later approved commit work:
     ```bash
     git -C "$STOW_DIR" rev-parse HEAD
     git -C "$STOW_DIR/refs/dev-env" rev-parse HEAD
     ```
   - Run status in both repositories:
     ```bash
     git -C "$STOW_DIR" status --short
     git -C "$STOW_DIR/refs/dev-env" status --short
     ```
   - If neither repository has staged, unstaged, or untracked changes, report that there is nothing to commit and stop.
   - Continue with only the repositories that have changes.

2. **Run pre-commit dots-check before reviewing content**
   - In every changed repository, scan unstaged tracked changes and untracked files. Run the scanner from that repository so it resolves the correct Git root:
     ```bash
     cd "$STOW_DIR" && "$HOME/.dots/.agents/skills/dots-check/scripts/scan.rb" --unstaged --untracked
     cd "$STOW_DIR/refs/dev-env" && "$HOME/.dots/.agents/skills/dots-check/scripts/scan.rb" --unstaged --untracked
     ```
   - If a changed repository has staged changes, also run its default staged scan from that repository.
   - Interpret exit codes separately for each repository:
     - `0`: continue.
     - `1`: findings present. Inspect each reported line in the same source that was scanned: the worktree for `--unstaged` or `--untracked`, and the index for the default staged scan. Then stop and summarize the findings with their repository.
       - For a `high_entropy` finding, use the source context to distinguish an opaque token from structured text. If the matched value is clearly an ordinary filesystem path, such as an environment-variable-rooted path with normal directory components, label it `likely false positive (path)` and recommend explicitly ignoring that specific finding.
       - Do not classify a finding as a path false positive if any component resembles a credential or opaque token. Never auto-ignore a finding.
       - Ask the user whether to fix or explicitly ignore each finding. If the user explicitly ignores a finding, remember its repository/rule/path/snippet as an expected finding for the post-commit scan.
     - `2`: usage/fatal error. Stop and report the error.

3. **Inspect all uncommitted changes**
   - Review changed paths and stats in every changed repository:
     ```bash
     git -C <repo> status --short
     git -C <repo> diff --stat
     git -C <repo> diff --cached --stat
     git -C <repo> ls-files --others --exclude-standard
     ```
   - Read diffs for tracked changes. Use targeted `git -C <repo> diff -- <paths>` / `git -C <repo> diff --cached -- <paths>` commands when the full diff is large.
   - For untracked files, list the files first, then read only relevant text files. Do not dump large binaries or generated artifacts.

4. **Check repo fit**
   - Run `$STOW_DIR/bin/stow_check`. Stop on any conflict.
   - Treat `$STOW_DIR` as the machine's active dotfiles repository.
   - When `MACHINE_NAME=squirrel`, shell/editor/terminal/tmux/Ghostty/Hammerspoon config, themes, local helper scripts, and shared agent skills/config belong there.
   - When `MACHINE_NAME=oma`, only Oma-specific wiring and config belong there; shared rules and skills belong in pull-only `$HOME/.dots`.
   - Treat `refs/dev-env` as the development-environment reference repository. Documentation belongs there; executable configuration, credentials, and runtime state do not.
   - Flag changes as questionable if they look like:
     - secrets, credentials, auth/session files, raw provider responses, or private tokens
     - runtime caches, generated archives, logs, screenshots, or app data
     - project-specific application code that belongs under `$DEV_ROOT/projects/...`
     - local-only settings that should live in `.private/` (non-secret settings) or an ignored file such as `.private/.env` (secrets) instead of the shared dotfiles history
   - If any change does not clearly fit its repository's purpose, call it out and ask the user before suggesting it in a commit group.

5. **Infer commit-message style from history**
   - Read history in every changed repository:
     ```bash
     git -C <repo> log --oneline -50
     ```
   - Follow the commit-subject rules in the global agent instructions.
   - Use each repository's history to choose established area and component names. Do not copy an area name from one repository when it does not describe the other repository's change.

6. **Prepare and present focused commits**
   - Group changes by repository first, then by purpose rather than file extension.
   - Keep unrelated areas separate, for example:
     - agent skill behavior/docs
     - Pi permission/config changes
     - tmux/session config
     - Neovim plugin config
     - browser monitoring helpers
     - dev-env references/docs
   - For each suggested commit, provide:
     - repository (`dots` or `refs`)
     - commit subject
     - short rationale
     - exact repository-relative paths to include
     - any paths to exclude or handle separately
   - If a group is mixed or risky, say what needs user guidance.
   - Present the groups and wait for explicit approval before staging or committing.
   - Include `Needs your decision` only when the agent cannot proceed without user input, such as a dots-check finding or questionable repo fit. Do not use it to tell the user to stage or commit manually.

7. **After explicit approval, create the approved commits**
   - State each repository's exact approved paths and commit subjects.
   - Stage only those paths in the stated repository and create the approved commits there.
   - Never stage from the parent repository as a substitute for committing `refs/dev-env` directly.
   - Do not ask the user to stage or commit manually unless they specifically request Git commands instead.

8. **After approved commits, scan the new commits**
   - This step applies only if the user gives explicit approval to stage/commit specific groups and commits are created in this session.
   - For each repository where a commit was created, count commits since that repository's starting commit:
     ```bash
     git -C <repo> rev-list --count <starting_head>..HEAD
     ```
   - If the count is greater than zero, run the scanner from that repository:
     ```bash
     cd "$STOW_DIR" && "$HOME/.dots/.agents/skills/dots-check/scripts/scan.rb" --last-commits <dots-count>
     cd "$STOW_DIR/refs/dev-env" && "$HOME/.dots/.agents/skills/dots-check/scripts/scan.rb" --last-commits <refs-count>
     ```
   - If the scan returns `0`, report that repository's post-commit dots-check passed.
   - If the scan returns `1`, compare findings against findings the user explicitly approved ignoring during the pre-commit scan. Treat a finding as expected only when the repository, rule, path, and relevant snippet clearly match the approved finding. Stop and ask the user about any new or changed finding.
   - If the scan returns `2`, stop and report the scanner error.
   - Report post-commit scan results only for repositories where new commits were created.

## Output format

In the approval preview, show the pre-commit scan results, repo-fit review, and suggested commits. Omit the post-commit section.

```text
Pre-commit dots-check:
- [dots|refs]: pass|findings|error

Repo-fit review:
- ok: ...
- questionable: ...

Suggested commits:
1. [dots|refs] <subject>
   Include:
   - path
   Rationale: ...
```

List only repositories that were scanned. End the approval preview with the exact question: `proceed with all the commits?`

After creating commits, report the commit IDs and subjects, followed by the scan results:

```text
Post-commit dots-check:
- [dots|refs]: pass|expected findings|unexpected findings|error
```

Add a `Needs your decision:` section only when the agent is blocked and cannot proceed without user input. Do not add it merely because approval is pending.
