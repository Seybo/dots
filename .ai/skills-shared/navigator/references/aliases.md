# Navigator Aliases

Use this file to map vague user wording to likely capabilities. The exact source of truth remains the named skill or reference file.

## Navigator

- `/skill:navigator <question>` → find a skill, command or abbreviation. Only `/skill:navigator update` refreshes the inventory.

## GitHub / PRs

- `review PR`, `review my branch`, `code review` → ask Pi directly. For a guided review in Hunk, use `/skill:hunkit`.
- `hunk`, `guided diff`, `explain commit`, `last commits`, `squash PR review`, `review PR as one commit`, `explain current hunk`, `expall`, `revall`, `review hunks`, `narrative diff`, `intent-first hunks`, `task-aware commit explanation`, `skip repeated hunks`, `show skipped`, `continue to next commit`, `walk PR commits`, `bare expit after hunkit` → `/skill:hunkit [--last <count>|--squash|--diff|<commit>] [--task <path>]`
- `inline comments`, `review ID`, `GitHub review URL` → follow the GitHub PR review rule in `.ai/rules/agent-ops.md`.

## Linear / tasks

- `Linear issue`, `my issues`, `search issues`, `publish issue update`, `change issue status` → `/skill:linear-issues`
- `create project`, `project setup`, `new project workspace`, `project task root` → `/skill:projectit`
- `feature brief`, `group related tasks`, `split feature into drafts`, `featureit` → `/skill:featureit`
- `create task`, `task folder`, `task.md`, `import Linear issue`, `convert draft` → `/skill:taskit`
- `draft task`, `save this for later`, `capture context` → `/skill:draftit`
- `start task`, `work on task` → `/skill:workit`
- `implement task non-stop` → `/skill:workit <task_id> non-stop`

## Local dev environment / dotfiles

- `local dev environment`, `dev env`, `dev-env refs`, `refs/dev-env` → read `$STOW_DIR/refs/dev-env`
- `permission`, `allowlist`, `approval prompt`, `agent permissions`, `pi permissions` → `/skill:agent-permissions`
- `publish dots`, `secret scan`, `sensitive data`, `dotfiles check` → `/skill:dots-check`
- `backup status`, `backup coverage`, `dotfiles backup` → `/skill:dots-backup`
- `prepare dots commit`, `commit dotfiles`, `suggest commits` → `/skill:dots-commit`
- `complete session cleanup`, `clean up this session` → `/skill:cleanit` (explicit invocation only)
- `disk usage`, `losing disk space`, `macOS caches`, `APFS snapshots` → `/skill:disk-cleanup` (explicit invocation only)
- `DaVinci Resolve stuck` → `/skill:misc-helper davinci-kill`
- `reset tmux bar`, `stuck attention badge` → `/skill:misc-helper tmux-bar-reset`

## Themes / UI

- `theme`, `colors`, `Ghostty`, `Starship`, `fzf`, `tmux theme`, `Lazygit`, `Hunk theme`, `env-active` → `/skill:theme`

## Neovim / app help

- `nvim plugin`, `neovim plugin`, `terminal app`, `how do I use app/plugin` → `/skill:app-help`
- `update nvim plugins`, `lazy-lock`, `plugin bump` → `/skill:nvim-update`

## Ruby / Rails

- `pry`, `rails console`, `ruby console`, `run in console` → `/skill:run-in-pry`

## Browser automation

- `browser automation`, `test web page`, `inspect page`, `playwright`, `UI review`, `design feedback` → `/skill:playwright-cli`

## Docs

- `docs`, `documentation`, `api reference`, `how do I use library`, `version migration`, `CLI usage` → `/skill:find-docs`
- `search web`, `web research`, `current public information`, `compare options` → `/skill:web-search`

## Explanation

- `/skill:expit`, `explain this differently`, `try another explanation approach` → `/skill:expit` (explicit invocation only)
- `explain flow`, `what happens when`, `walk me through feature` → `/skill:explain-flow`

## Planning / communication

- `grill me`, `stress-test`, `challenge this plan`, `grilling` → `/skill:grilling` or `/skill:grillme`

## Abbreviations

- `add abbreviation`, `change shorthand`, `remove abbreviation` → `/skill:abbreviations` (explicit invocation only)
- `00ae`, `at ease` → stop and wait for further instructions.
- `00an`, `agent noise` → say only what still needs doing; do not do the work.
- `00ao` → answer only after investigating; do not change files or state.
- `00cpm`, `copy Markdown` → copy the referenced content to the clipboard as Markdown.
- `00cps`, `copy for Slack` → copy as Slack mrkdwn and verify the clipboard.
- `00da`, `draft all` → present planned tasks one at a time for manual drafting, grilling, and conversion.
- `00gf` → give feedback on referenced text or idea.
- `00imp` → implement using the development principles, favoring simple code over special cases.
- `00ms`, `merged PR` → monitor the staging deployment, then QA the deployed changes.
- `00ns`, `propose next steps` → end every response with a proposed next step until the PR is ready to merge.
- `00osq` → state objections, suggestions, or questions, or confirm all clear and correct.
- `00ss`, `skill self-serve` → complete the skill workflow and routine setup yourself; ask only when you need access, approval, or a decision.
- `00uw` → `/skill:web-search`
