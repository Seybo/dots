# Navigator Capability Map

This file is the curated, human-friendly map. Keep it concise. Generated inventory lives in `inventory.generated.md`.

## Navigator

- `/skill:navigator <question>` — ask what tool, skill, command, abbreviation, or source to use.
- `/skill:navigator update` — the only valid update trigger; refreshes generated inventory and uncategorized lists.

## GitHub / PRs / code review

- `/skill:super-review` — default deep code-review workflow for PRs, branches, diffs, and uncommitted changes.
- `/skill:hunkit [--last <count>|--squash|--diff|<commit>] [--task <path>]` — launch Hunk for the latest commit by default, a fixed recent commit sequence, the current branch's open PR as one synthetic commit, working-tree changes, or one explicit commit, then explain or review hunks in narrative order.
- `/skill:claude-super-fix` — verify and apply real, in-scope fixes from a saved super-review report.
- `/skill:addressit` — interactively fetch and address GitHub PR review comments one at a time.
- `/skill:autofix` — import, decide, implement, and repeatedly review GitHub or local Reported Issues.
- `/skill:delete-merged-branches` — delete local git branches that were merged and removed from remote.
- GitHub PR review fetch rule — source: `.ai/rules/pi-global.md`, loaded through every Pi profile's `AGENTS.md` symlink, and project `AGENTS.md` files.

## Shortcut / task workflow

- `/skill:shortcut` — read Shortcut stories, create minimal Shortcut stories, and update story descriptions.
- `/skill:projectit` — create a project task root, expected code directory, and git repo for the task workflow.
- `/skill:featureit` — save a settled Grillme result as one optional `env` Feature, then propose and create an approved ordered draft split.
- `/skill:taskit` — create task folders under a registered project's task root, or create a Shortcut story from `task.md`.
- `/skill:draftit` — save selected conversation context into a draft task folder.
- `/skill:workit` — start work from an existing task folder.
- `/skill:guideit` — walk through a completed Workit step's unstaged changes and stage approved work with permission.
- `/skill:handit` — pass an active Pi task session to mobile discussion, then reconcile its return in the original session.
- `/skill:sumit` — summarize a task file into PR-description text with reviewer gotchas and copy it to the clipboard.
- `/skill:autowork --status` — show the current read-only Autoimplement and Autofix status for one Task.
- `/skill:autoimplement` — autonomously implement, review, correct, and complete one authored Task.

## Local dev environment / dotfiles

- `/skill:agent-permissions` — explain or update Claude Code and Pi command permissions/allowlists.
- `/skill:dots-backup` — report dotfiles backup destinations, coverage, overlaps, and stored run status.
- `/skill:dots-check` — scan dotfiles changes for secrets or sensitive data before publishing.
- `/skill:dots-commit` — review uncommitted dotfiles changes and suggest focused commit groups and messages.
- `/skill:skills-manager` — audit and manage external Claude and Pi skills through the controlled installer.
- `/skill:misc-helper` / `/misc-helper` — run small personal helper utilities, currently DaVinci Resolve process cleanup.
- Dev-env refs — source: `~/.dots/refs/dev-env`.
- Dots repo rules — source: `~/.dots/AGENTS.md` and `.ai/rules/pi-global.md`, loaded through every Pi profile's `AGENTS.md` symlink.

## Themes / UI environment

- `/skill:theme` — create, update, and debug environment themes across Ghostty, Neovim, Starship, fzf, tmux, Pi, Claude Code, Lazygit, and Hunk.

## Neovim / terminal app help

- `/skill:app-help` — answer short how-to questions about terminal apps and Neovim plugins using local registry docs.
- `/skill:nvim-update` — audit whether pinned Neovim lazy.nvim plugins can be safely bumped. Report only; never edit.

## Ruby / Rails console

- `/skill:run-in-pry` — run Ruby code inside a project's Pry/Rails console setup.

## Browser automation

- `/skill:playwright-cli` — automate browser interactions, inspect pages, test web flows, and work with Playwright tests.

## Documentation lookup

- `/skill:find-docs` — fetch current documentation, API references, and examples for libraries, frameworks, SDKs, CLIs, and cloud services.
- `/skill:web-search` — search current public information through the isolated Brave broker.

## Explaining code and flows

- `/skill:expit` — explicitly explain a supplied or recent subject using ordered example approaches.
- `/skill:explain-file` — explain one file paragraph by paragraph.
- `/skill:explain-flow` — trace how a specific feature or flow executes through a codebase.

## Planning / communication modes

- `/skill:grilling` — stress-test a plan or design with relentless one-question-at-a-time interviewing.
- `/skill:grillme` — legacy/direct plan-grilling command.
- `/skill:grillme-docs` — plan-grilling variant that also maintains domain docs.
- `/skill:domain-modeling` — sharpen domain terminology, ubiquitous language, glossary entries, and ADRs.
- `/skill:caveman` — compressed communication mode for lower token usage.

## Abbreviations

- `00ae` — at ease: another agent will work on this; stop and wait for further instructions.
- `00ao` — answer only after investigating; do not change files or state.
- `00cc` — copy referenced content exactly to the system clipboard.
- `00cl` — clean up unused resources from this session, including worktrees with only verified, no-longer-needed changes made by this session.
- `00ex` — explain referenced text in simple, precise terms.
- `00gf` — give feedback on referenced idea or text.
- `00imp` — implement the solution using the development principles, favoring simple code over special cases.
- `00osq` — state objections, suggestions, or questions, or confirm everything is clear and correct.
- `00rtfm` — apply the development principles to the solution and report the updates.
- `00rvu` — review unstaged changes only; do not run specs or RuboCop.
- `00rw` — rewrite the response using precise, natural, simple, concise wording.
- `00ss` — skill self-serve: handle routine setup, complete the workflow, and verify the result; ask only for access, approval, or a decision you need.

## Pi system docs

Use Pi docs only when the question is about Pi itself, its SDK, extensions, themes, skills, prompt templates, TUI, keybindings, custom providers, models, or packages.

Primary docs root:

```text
/Users/inseybo/.asdf/installs/nodejs/24.0.1/lib/node_modules/@earendil-works/pi-coding-agent/docs
```
