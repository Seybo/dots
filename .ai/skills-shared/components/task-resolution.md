# Task resolution (shared)

Single source of truth for resolving a task project, task ID, and code checkout.
Used by the task skills, workspace launcher and Pi task permissions.

Runtime files:

- private registry: `$STOW_DIR/.private/projects.yml`
- project layouts: `$STOW_DIR/.private/tmuxinator/`
- task root: `<registered-checkout-root>/_tasks/`

## Machine roots

`DEV_ROOT` is the machine’s development tree. `STOW_DIR` is its active dotfiles checkout. Use the active machine’s private registry, not the shared code checkout.

The exact registry value `$STOW_DIR` resolves through that environment variable.
Registry paths beginning with `/` are absolute. Expand paths beginning with `~`
against the current user's home. Resolve every other `checkout_path` or
`code_root` relative to `DEV_ROOT`. Prefer relative registry paths for projects
beneath `DEV_ROOT` so the registry remains portable.

## Project registry

`$STOW_DIR/.private/projects.yml` contains `version: 2`, the allowed `project_groups` for Projectit, and a `projects` mapping. The examples below are entries under `projects`.
There is no shared registry to merge or fall back to. Project keys must start
with a lowercase letter and may contain lowercase letters, digits, `_`, and `-`.

Every project has a `checkout_layout` and defaults to `task_provider: local`.

### Direct checkout

Use `direct` for an existing standalone checkout, including an ad-hoc GitHub
clone:

```yaml
rails:
  checkout_layout: direct
  checkout_path: oss/rails
  task_provider: local
```

Any directory inside `checkout_path` resolves to `rails`; the code working
directory is exactly `checkout_path`. A direct project has one checkout path.
To relocate or reclone it, update `checkout_path` manually.

### Ordinal workspaces

Use `ordinal_workspaces` for the existing multi-checkout layout:

```yaml
acme_store:
  checkout_layout: ordinal_workspaces
  code_root: projects/acme/store
  tmux_layout: acme_store
  task_provider: local
```

Checkouts live below `code_root` in canonical ordinal folders such as `1st`,
`2nd`, and `28th`. A session alias selects one workspace:

```text
acme_store2 -> project acme_store, workspace 2nd
```

`env` is a direct infrastructure project mapped to `$STOW_DIR`.

## Registering a direct project

Registration is manual. Do not infer a project from a Git remote or mutate the
registry automatically. Add a direct entry to `projects.yml` with the friendly
name and checkout path you choose.

A project's task root is derived from its registered checkout location:

- `direct`: `<checkout_path>/_tasks/`
- `ordinal_workspaces`: `<code_root>/_tasks/`

The task root is shared by every ordinal workspace and is itself a separate Git
repository. On first `/taskit` or `/draftit` use for a
registered project, create its missing task root there. Task-consuming/reporting
skills never create missing task roots.

## Resolving a project

1. An explicit project argument uses the matching registry key. Ordinal session
   aliases are valid only for `ordinal_workspaces` projects.
2. Without an explicit project, match the current directory against registered
   checkout paths or task roots. A direct checkout resolves to its root. An
   ordinal checkout resolves to the canonical ordinal folder below its code
   root. A directory inside a registered task root resolves to that project.
3. If no project matches, stop and ask the user to register the checkout in
   `projects.yml` or pass a registered project explicitly. Do not guess.

An explicit project maps to its derived task root. A direct project needs no
workspace selection. An ordinal project selects a workspace in this order:
explicit session alias, workspace inferred from the current directory, then
user input.

## Task selection

Task folders remain directly below the project task root:

```text
<task-root>/<task-id>-<slug>/
```

Local tasks use zero-padded four-digit IDs such as `0001`. Linear preparation uses full identifiers such as
`ACME-123` and folders such as `ACME-123-fix-checkout`; keep UUID separately in
`config.json` under `linear`. For explicitly configured `task_provider: linear`
projects, Taskit and the Linear CLI support identifier/URL import, draft conversion,
explicit Markdown updates and Shaka handoff. The registry's `linear` mapping
requires exact `workspace` (URL key), `team` and `status` names; `project` is optional.
Verify these with authenticated discovery before enabling configuration. Linear
Taskit never creates/switches code branches. Do not add branch inference or Linear
execution to Workit; it retains numeric selectors.

Select a local task by numeric folder prefix, e.g. `/workit 0001`. If the project
can be inferred from the checkout, omit its name. If no ID is supplied, offer
the recent-task picker. Require a single matching task folder containing
`task.md`. Never guess the task from a branch name or select the newest task
automatically.

## Optional Features

A Feature groups related drafts and Tasks within one registered project while
keeping their folders flat. Features are optional; existing and simple drafts
and Tasks remain unfeatured.

Feature files live at:

```text
<task-root>/features/<feature-slug>.md
```

`<feature-slug>` follows Draftit's slug rules and matches
`^[a-z][a-z0-9-]*$`. A featured draft or Task starts with this exact first line,
before `# Story details` or any other content:

```md
Feature: [<feature-slug>](../features/<feature-slug>.md)
```

The relative path is stable because draft and numbered Task folders remain
direct children of `<task-root>/`. Never nest those folders below `features/`.

A Feature file contains its stable shared brief and this final first-level
inventory section:

```md
# Drafts and tasks

- [draft01](../draft01/task.md)
- [0001-example-task](../0001-example-task/task.md)
```

Keep inventory links in approved work order. Draftit appends a draft only after
creating its `task.md`; Taskit replaces that link after successfully renaming
the draft folder. The Task reference is authoritative for Feature membership;
the Feature inventory is an automatically maintained index. Do not scan Feature
files to infer membership. Shared Feature context supplies the goal, scope, and
constraints, while task-specific `task.md` and `steps.md` content wins when the
texts conflict.

When a workflow uses authored Task intent, inspect the exact first line for the
Feature reference. After detecting it, resolve the link relative to the Task
folder and read the complete Feature file before using the complete `task.md` or
`steps.md` as task-specific instructions. Use the Feature goal, scope, and shared
constraints as background; do not treat its inventory as Task requirements or
copy that inventory into derived output. A normal read failure may stop the
workflow without custom recovery. When the exact reference is absent, do not
load Feature context and preserve existing unfeatured behavior.

## Local task branch rules

For `task_provider: local`, Taskit never creates or switches a branch. An
explicit Workit invocation authorizes creating the one deterministic new Task
branch defined by [`task-branch-config.md`](task-branch-config.md) when the
checkout is on a protected branch. Otherwise local task skills use the current
branch and do not infer, create, rename, or switch one. Refuse `main` and
`master` for local/ad-hoc work, except:

- `env` may use either branch.
- Any registered project whose project key starts with `my_` may use either branch.

Workit must read [task-branch-config.md](task-branch-config.md) before setting
up the local branch or recording metadata. Only Workit accepts an explicit
`--base <ref>` for local task branch creation.

## Safety fallbacks

- Never create code checkouts automatically.
- Never guess an unregistered project or an arbitrary-branch task mapping.
- Stop on ambiguous task-folder prefix matches.
- Projects default to `task_provider: local`. Linear requires explicit configuration.
  Linear preparation and Shaka handoff do not authorize automatic writes or Workit execution.
