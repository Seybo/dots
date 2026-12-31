# Navigator Capability Map

This file is the curated, human-friendly map. Keep it concise. Generated inventory lives in `inventory.generated.md`.

## Navigator

- `/skill:navigator <question>` — ask what tool, skill, command, abbreviation, or source to use.
- `/skill:navigator update` — the only valid update trigger; refreshes generated inventory and uncategorized lists.

## GitHub / PRs / code review

- Ask Pi directly for a code review. For an interactive walkthrough, use Hunkit.
- `/skill:hunkit [--last <count>|--squash|--diff|<commit>] [--task <path>]` — launch Hunk for the latest commit by default, a fixed recent commit sequence, the current branch's open PR as one synthetic commit, working-tree changes, or one explicit commit, then explain or review hunks in narrative order.
- For a GitHub review URL or ID, fetch both the review body and inline comments. See `.ai/rules/agent-ops.md`.

## Linear / task workflow

- `/skill:linear-issues` — read or search issues, list assigned work, create issues, publish updates or change status.
- `/skill:projectit` — create a task repository, first code workspace, tmuxinator layout and project entries.
- `/skill:featureit` — research a feature idea, save the Feature file and hand it to Grillme or Draftit.
- `/skill:taskit` — create a local task or, for a registered Linear project, import an issue or convert a draft.
- `/skill:draftit` — save selected conversation context into a draft task folder.
- `/skill:workit` — start an existing task, step by step or non-stop. Without an ID, choose from recent tasks.

## Local dev environment / dotfiles

- `/skill:agent-permissions` — explain or update Pi command permissions/allowlists.
- `/skill:dots-backup` — report dotfiles backup destinations, coverage, overlaps, and stored run status.
- `/skill:dots-check` — scan dotfiles changes for secrets or sensitive data before publishing.
- `/skill:dots-commit` — scan changes, propose focused commits and create the approved ones.
- `/skill:cleanit` — clean up session resources unless post-merge actions are pending.
- `/skill:disk-cleanup` — investigate macOS disk usage, caches and APFS snapshots. Clean only approved targets.
- `/skill:misc-helper` — stop a stuck DaVinci Resolve process (`davinci-kill`) or reset the tmux attention bar (`tmux-bar-reset`).
- Dev-env refs: `$STOW_DIR/refs/dev-env`. Repository rules: `AGENTS.md`. Shared Pi rules: `.ai/rules/pi-global.md`.

## Themes / UI environment

- `/skill:theme` — create, update or debug environment themes for Ghostty, Alacritty, Neovim, Starship, fzf, tmux, Pi, Hermes, Lazygit and Hunk.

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
- `/skill:explain-flow` — trace how a specific feature or flow executes through a codebase.

## Planning / communication modes

- `/skill:grilling` — stress-test a plan one question at a time.
- `/skill:grillme` — explicitly start a planning interview and save settled decisions when working from a file.

## Abbreviations

- `/skill:abbreviations` — add, change or remove shorthand instructions.
- `00ae` — stop and wait for further instructions.
- `00an` — report only outstanding work in one or two sentences. Do not act.
- `00ao` — answer only after investigating; do not change files or state.
- `00cpm` — copy the referenced content as Markdown.
- `00cps` — copy as Slack mrkdwn and verify the clipboard.
- `00da` — present planned tasks in order for manual Draftit → Grillme → Taskit, advancing only on request.
- `00gf` — give feedback on referenced idea or text.
- `00imp` — implement using the development principles, favoring simple code over special cases.
- `00ms` — monitor deployment of a merged PR to staging, then QA the changes and share results and links.
- `00ns` — end every response with a proposed next step until the PR is ready to merge.
- `00osq` — state objections, suggestions, or questions, or confirm everything is clear and correct.
- `00ss` — skill self-serve: handle routine setup, complete the workflow, and verify the result; ask only for access, approval, or a decision you need.
- `00uw` — use web search.

## Pi system docs

Use Pi docs only when the question is about Pi itself, its SDK, extensions, themes, skills, prompt templates, TUI, keybindings, custom providers, models, or packages.

Use the documentation directory named by the current Pi session. For the local install layout, see `.agents/skills/app-help/apps/pi.md`.
