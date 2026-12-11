# Navigator Aliases

Use this file to map vague user wording to likely capabilities. The exact source of truth remains the named skill or reference file.

## GitHub / PRs

- `github`, `gh`, `pr`, `pull request`, `review PR`, `review my branch`, `look at diff`, `code review` → `/skill:super-review`
- `hunk`, `guided diff`, `explain commit`, `last commits`, `squash PR review`, `review PR as one commit`, `explain current hunk`, `expall`, `revall`, `review hunks`, `narrative diff`, `intent-first hunks`, `task-aware commit explanation`, `skip repeated hunks`, `show skipped`, `continue to next commit`, `walk PR commits`, `bare expit after hunkit` → `/skill:hunkit [--last <count>|--squash|--diff|<commit>] [--task <path>]`
- `fix super-review`, `address super-review findings`, `apply review fixes` → `/skill:claude-super-fix`
- `review comments`, `address comments`, `inline comments`, `review id` → `/skill:addressit`
- `import review`, `fix imported review`, `reported issues`, `autofix` → `/skill:autofix`
- `stale branches`, `merged branches`, `delete branches` → `/skill:delete-merged-branches`

## Shortcut / tasks

- `shortcut`, `story`, `stories`, `clubhouse` → `/skill:shortcut`
- `create project`, `project setup`, `new project workspace`, `project task root` → `/skill:projectit`
- `feature brief`, `group related tasks`, `split feature into drafts`, `featureit` → `/skill:featureit`
- `create task`, `task folder`, `task.md`, `shortcut story from task` → `/skill:taskit`
- `draft task`, `save this for later`, `capture context` → `/skill:draftit`
- `start task`, `work on task` → `/skill:workit`
- `guide changes`, `review unstaged changes`, `mobile-friendly change review` → `/skill:guideit`
- `hand off session`, `mobile discussion`, `pass to phone`, `receive mobile notes` → `/skill:handit`
- `summarize task`, `task summary`, `PR text from task`, `PR description from task` → `/skill:sumit`
- `task status`, `autowork status`, `current task workflow state` → `/skill:autowork --status`
- `autonomous task`, `orchestrate task`, `run task workflow automatically` → `/skill:autoimplement`

## Local dev environment / dotfiles

- `local dev environment`, `dev env`, `dev-env refs`, `refs/dev-env` → read `~/.dots/refs/dev-env`
- `permission`, `allowlist`, `approval prompt`, `agent permissions`, `pi permissions`, `claude permissions` → `/skill:agent-permissions`
- `publish dots`, `secret scan`, `sensitive data`, `dotfiles check` → `/skill:dots-check`
- `backup status`, `backup coverage`, `dotfiles backup` → `/skill:dots-backup`
- `prepare dots commit`, `commit dotfiles`, `suggest commits` → `/skill:dots-commit`
- `install external skill`, `update external skill`, `audit skill` → `/skill:skills-manager`
- `davinci`, `resolve stuck`, `kill resolve`, `stuck app process` → `/skill:misc-helper` or `/misc-helper davinci-kill`

## Themes / UI

- `theme`, `colors`, `ghostty`, `starship`, `fzf`, `tmux theme`, `zellij`, `lazygit`, `hunk theme`, `env-active` → `/skill:theme`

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
- `explain file`, `walk through file` → `/skill:explain-file`
- `explain flow`, `what happens when`, `walk me through feature` → `/skill:explain-flow`

## Planning / communication

- `grill me`, `stress-test`, `challenge this plan`, `grilling` → `/skill:grilling` or `/skill:grillme`
- `grill with docs`, `grill and document`, `grillme-docs` → `/skill:grillme-docs`
- `domain model`, `ubiquitous language`, `glossary`, `ADR`, `architecture decision` → `/skill:domain-modeling`
- `caveman`, `be brief`, `less tokens`, `compressed` → `/skill:caveman`

## Abbreviations

- `00ae`, `at ease`, `another agent will work on it` → stop working on this and wait for further instructions.
- `00ao` → answer only after investigating; do not change files or state.
- `00cc` → copy referenced content exactly to the system clipboard.
- `00cl`, `clean up this session`, `remove unused worktrees` → clean up unused session-owned resources; leave worktrees intact if ownership or need is unclear.
- `00ex` → explain referenced text.
- `00gf` → give feedback on referenced text or idea.
- `00imp` → implement using the development principles, favoring simple code over special cases.
- `00osq` → state objections, suggestions, or questions, or confirm all clear and correct.
- `00rtfm` → read the development principles, update the solution to follow them, and report the updates.
- `00rvu` → review unstaged changes only; no specs or RuboCop.
- `00rw` → rewrite the response using precise, natural, simple, concise wording.
- `00ss`, `skill self-serve` → complete the skill workflow and routine setup yourself; ask only when you need access, approval, or a decision.
