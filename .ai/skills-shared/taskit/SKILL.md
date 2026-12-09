---
name: taskit
description: >-
  Create a new local task folder and task.md file under a registered project's task root,
  or create a Shortcut story from a story ID or a task.md whose Shortcut epic is present or supplied during conversion.
  Also imports Linear issues or converts drafts for explicitly configured Linear projects, with Shaka handoff and no branch setup.
  Supports a manual task name, a Shortcut story ID, a Linear identifier/URL, a task.md path, a draftNN reference,
  or inferring the project and Shortcut story ID from the current git branch.
  Command-only skill. In Pi, invoke via /skill:taskit; /taskit is also
  accepted where that alias is exposed.
disable-model-invocation: true
---

# Taskit

This is a command-only skill.

## Invocation

In Pi, use either:

```text
/skill:taskit
/taskit
/taskit <project>
/taskit <project> <task name>
/taskit <project> <story_id>
/taskit <project> <story_id> --base <full-base-branch-or-ref>
/taskit <project> <path-to-task.md>
/taskit <project> draftNN
/taskit <project> draftNN --parent <linear-identifier-or-url>
```

With no arguments, infer the project from the current git checkout and infer a Shortcut story ID from the branch only when the project's registry entry has `task_provider: shortcut`.
With one token, treat it as `<project>` only when it matches a registered task project; otherwise infer `<project>` from the current working directory and treat the token as the selector/task name.
With two or more tokens, treat the first token as `<project>` only when it matches a registered task project; otherwise infer `<project>` from the current working directory and treat all tokens as the selector/task name.
`--base <full-base-branch-or-ref>` is optional for registered workspace Shortcut mode. It tells `/taskit` to create the generated task branch from that exact base branch/ref. Do not infer a base from a numeric parent task/story ID.
`--parent <identifier-or-url>` is optional only for Linear draft/path conversion.
Reject it for local/Shortcut tasks, existing-issue import and manual task names.
It selects a Linear parent issue, not a Project or Git base.

The selector/task name is interpreted as either:

- a **Shortcut story ID** if the selected project has `task_provider: shortcut` and the selector is a single token of digits only (e.g. `12345`); for `task_provider: local` projects, numeric selectors remain local/manual task names
- a **draft reference** if it is a single token matching `^draft\d{2}$`, resolved to `<task-root>/draftNN/task.md`; for a `task_provider: shortcut` project, Taskit obtains missing epic state when the file has `Name:`
- a **task markdown path** if it is a single existing path ending in `.md` or `.markdown`; for a `task_provider: shortcut` project, Taskit obtains missing epic state when the file has `Name:`
- a **manual task name** otherwise (preserve spaces)

Examples:

```text
/taskit
/taskit shaka_gtm
/taskit my_budget_app Create budget tracking app
/taskit misc_notes Set up notes sync
/taskit shaka_gtm 147831
/taskit shaka_gtm 22222 --base origin/mikhail/sc-11111/parent-task
/taskit shaka_gtm $DEV_ROOT/projects/shaka/gtm/_tasks/123-foo/task.md
/taskit shaka_gtm draft01
/taskit my_budget_app draft01   # local conversion if task.md has no complete Story details
/taskit draft01                 # project inferred from cwd when possible
/taskit Switch to tmuxinator    # project inferred from cwd when possible
```

Do not auto-use this skill from a general task-management request. Wait for the explicit slash command, a shown exact bare continuation reply, or an authorized automatic handoff from Grillme or Draftit. In an active menu, the shown number is equivalent to its keyword for the preserved draft.

## What it does

In manual mode, create a local task folder inside the selected project and create a `task.md` file inside it.

Shortcut is used only in explicit Shortcut mode for projects whose registry entry has `task_provider: shortcut`: a numeric story ID, an inferred branch story ID, or an existing `task.md` whose first `# Story details` section has `Name:` and either an existing `Epic:` or an epic supplied through Taskit's conversion continuation. Projects with `task_provider: local` never call Shortcut; all selectors and task files remain local/manual.

For `draftNN` and task markdown path mode, inspect the existing file. In a `task_provider: shortcut` project, a file with `Name:` and resolved epic state creates a Shortcut story and renames the folder to `<story_id>-<slug>`; an unambiguous request for local conversion at the epic continuation keeps local conversion available. A `task_provider: local` project never creates a Shortcut story and is renamed to a sequential local task folder such as `0004-<slug>`.

An automatic-handoff authorization lasts only while Taskit proceeds without user input. Before any prompt or failure stop, end the authorization. If Taskit later resumes from that prompt, finish with the normal continuation menu rather than resuming automatic mode.

## Project and branch resolution

Resolve `<project>`, the Shortcut story ID, the code working directory, and the
workspace using the shared rules in
[`~/.ai/skills-shared/components/task-resolution.md`](../components/task-resolution.md).
Read that file whenever any of these must be inferred. In short:

- `<project>` must be registered in `$STOW_DIR/.ai/projects.yml`.
- When the first token is not a registered task project, infer `<project>` from the current working directory and treat the whole input as the selector/task name.
- Infer the Shortcut story ID from the current branch's `sc-<digits>` segment.
- Preserve an optional `--base <full-base-branch-or-ref>` exactly for registered workspace branch creation; do not interpret it as part of the selector/task name.
- An inferred story ID is handled exactly like Shortcut mode only when the project has `task_provider: shortcut`.
- If a needed project cannot be inferred, ask the user to pass it explicitly. A story ID is needed only for no-argument or one-project Shortcut inference on `task_provider: shortcut` projects.

`taskit` only creates task folders under the selected project's derived
`<task-root>/`; it never creates project roots or code checkouts.

## Optional Feature membership

For Draft reference and Task markdown path modes, recognize Feature membership
only when `task.md` starts with this exact line:

```md
Feature: [<feature-slug>](../features/<feature-slug>.md)
```

Follow the Feature contract in `../components/task-resolution.md`:

- validate the slug and require the linked
  `<task-root>/features/<feature-slug>.md` within the selected registered project
- the Task reference is authoritative; do not scan Feature files to infer
  membership
- before mutation, require the Feature's final `# Drafts and tasks` section to
  contain exactly one old inventory link:
  `- [draftNN](../draftNN/task.md)`
- precompute its final replacement as
  `- [<task-folder>](../<task-folder>/task.md)`
- after the successful no-clobber rename, replace the old inventory link while
  preserving its position in the ordered list
- do not modify or remove the Feature reference in `task.md`; its relative path
  remains correct because the folder depth does not change

A line beginning with `Feature:` that does not match the exact contract is
invalid Feature metadata; stop instead of treating it as a Task name. When no
Feature reference is present, all unfeatured behavior remains unchanged.

## Deferred decision gate

For Draft reference and Task markdown path modes, inspect `task.md` before any
story creation, folder rename, branch setup, or other state change.

A deferred-decision section is a first-level heading named exactly:

```md
# Deferred decisions
```

It must be the last first-level section. If it is not last, stop and ask the
user to move it to the end. If the section is absent or has no content, proceed
normally.

If the section contains any unresolved question:

1. Show the section and remind the user that deferred decisions remain.
2. Do not convert the draft yet.
3. Offer both ways to continue the preserved Taskit invocation:
   - reply with the exact bare keyword `approve` to convert without resolving
     the decisions
   - answer one or more displayed questions directly in normal language
4. Treat exact bare `approve` as explicit approval. Continue normally and
   preserve the deferred section; approval permits conversion but does not mark
   the decisions resolved.
5. Treat any other reply that clearly answers a displayed question as an
   explicit resolution instruction for `task.md`:
   - incorporate the answer as a concise requirement or decision in the most
     relevant non-deferred section, updating existing text instead of adding a
     duplicate when practical
   - remove the resolved question's complete Question / Why this is open /
     Recommendation block from `# Deferred decisions`
   - remove the heading and section when no deferred questions remain
   - do not add details beyond the user's answer
6. After updating `task.md`, run this gate again automatically. If every question
   is resolved, continue the preserved conversion without requiring the user to
   rerun Taskit. If questions remain, show only the remaining questions and keep
   this continuation active.
7. If a reply appears to answer a question but is ambiguous or incomplete, ask
   one focused clarification and keep the continuation active. An unrelated
   request ends the continuation.

A direct answer to a displayed question authorizes only the corresponding
`task.md` update and the conversion already requested. Never tell the user to
edit and rerun Taskit when their reply itself clearly resolves the decision.

## Linear provider route

Read the registry before selecting the provider. For `task_provider: linear`,
follow this route instead of the local/Shortcut numbered instructions below.
Do not infer an issue from a branch or treat a numeric selector as a Linear issue.

1. Resolve the explicit/inferred registered project through `task-resolution.md`.
   Accept a full identifier (`HC-123`), Linear issue URL, `draftNN`, or existing
   task Markdown path. Reject `--base`: Linear preparation does not set up branches.
   With no selector, ask for an issue identifier/URL or a draft. With a manual
   title, ask whether to create a provider-neutral draft through Draftit; do not
   turn a title into an issue implicitly. Before interpreting the selector, remove
   one optional `--parent <identifier-or-url>` pair; reject a missing value or
   duplicate option. Accept it only for draft/path conversion. Preserve it for
   this invocation; never infer a parent from the branch or collect it in Draftit.
2. Ensure the selected registered task root exists and is a Git repository,
   following the existing task-root initialization rule. This is task storage,
   not branch setup in the code checkout. For a draft/path, validate the source
   `task.md` is directly under the task root and run the Deferred decision gate
   above before any mutation. Preserve its approval semantics. Read `Existing issue:` in `# Story details`; never infer a target from References. A draft with that field updates the named issue rather than creating one. Reject `--parent` for these drafts. Resolve optional
   Feature metadata through the existing env-only Feature contract before mutation;
   never publish the Feature reference to Linear.
3. Read `../linear-issues/SKILL.md`. Use the single CLI at
   `$STOW_DIR/.pi/agent/extensions/linear/scripts/linear.rb`:
   - existing identifier/URL: `import-issue <project> <identifier-or-url>`
   - draft/path without `Existing issue:`: `convert-draft <project> <absolute-task.md> <type> [requester-uuid] [--parent <identifier-or-url>]`
   - draft/path with `Existing issue:`: `convert-draft <project> <absolute-task.md>`. Use the stored target and do not ask for its ID or a creation type. The Taskit invocation authorizes publishing the reviewed title and description to that issue. Before replacing its content, save and verify a read-only copy of the issue outside the draft and task destination. The CLI verifies the saved issue before renaming the draft. Keep the issue's status, assignment, labels, and parent unchanged.
   For new issues, use `Name:` from Story details. Infer Bug/Feature/Improvement/Chore from clear
   task intent; otherwise ask one focused question. Use a known requester UUID
   when available; otherwise the CLI assigns to the authenticated viewer.
   The registry supplies verified workspace/team/status and optional Project.
   Do not collect destination metadata in Draftit or create Projects. When a parent
   was supplied, pass it through `--parent`. The CLI resolves it before creation,
   sends its UUID as `parentId` in the same create mutation and verifies the
   returned parent UUID. Parent and child may belong to different accessible
   teams; parent selection does not change the child's configured destination.
4. Stop on failure. Do not rename after a failed or unverified remote write or blindly
   retry writes. After a confirmed write and a local failure, use the reported
   existing identity and saved metadata; never create another issue. Do not run
   any of the Shortcut branch setup or Workit continuation steps.
5. On success report `identifier - title`, URL, exact provider `branchName`, and
   `task_path`; when returned, also report the parent identifier and URL. The new
   child remains Shaka's work item; the parent only groups related issues.
   The folder prefix is the full identifier; immutable UUID is
   retained under `config.json`'s `linear` section. Both import and conversion
   record `Linear: <issue-url>` immediately after `Name:` in `task.md`'s first
   `# Story details` section. Conversion saves identity before adding the link
   and removes the draft-only `Existing issue:` field when present. It preserves all other authored content. For a featured conversion,
   replace the validated Feature inventory link after successful rename and
   verify both files agree, following the existing Feature contract.
6. End any earlier automatic-handoff authorization and offer only:

   ```text
   What's next?

   - shaka / 1 — implement the existing Linear issue with Shaka
   ```

   Preserve project, issue identifier/URL, exact branch name and local task path.
   Exact bare `shaka` or `1` selects the continuation. Only then load the installed
   external Shaka skill and follow its existing invocation workflow, passing the
   existing issue URL/identifier as the work item plus exact `branchName` and local
   `task_path` as context. Resolve the checkout through task-resolution; ask for
   the workspace when it cannot be inferred. Shaka owns claim and branch setup,
   including its `--branch` tracker input and any installed personal override.
   Do not create a duplicate issue, start Workit, invent a branch name, or modify
   the shared Shaka package. Any other reply ends this continuation.

Examples:

```text
/taskit shaka_hc HC-123
/taskit shaka_hc https://linear.app/shakacode/issue/HC-123/fix-checkout
/taskit shaka_hc draft01
/taskit shaka_hc draft01 --parent HC-503
```

All existing local and Shortcut routes below remain unchanged.

## Instructions

1. **Parse command arguments:**
   - detect and remove an optional `--base <full-base-branch-or-ref>` pair before resolving `<project>` / selector; call the value `base_ref` when present; reject `--base` without a following value
   - if there are no tokens after `/taskit`, infer `<project>` from the current checkout; infer `<story_id>` and use Shortcut mode only when the selected project has `task_provider: shortcut`
   - if there is exactly one token after `/taskit`:
     - if the token matches a registered task project, treat it as `<project>`; infer `<story_id>` and use Shortcut mode only when the project has `task_provider: shortcut`; otherwise ask for a local task name, `draftNN`, or task markdown path
     - otherwise infer `<project>` from the current working directory and use the token as the selector/task name
   - if there are two or more tokens after `/taskit`:
     - if the first token matches a registered task project, extract it as `<project>` and use all remaining text as the selector/task name
     - otherwise infer `<project>` from the current working directory and use the full argument string as the selector/task name
   - read the selected project's `task_provider` from `$STOW_DIR/.ai/projects.yml` before selecting a mode
   - decide the mode for the selector/task name in this order:
     - **Shortcut mode** if the project has `task_provider: shortcut` and the selector is a single token matching `^\d+$`
     - for a project with `task_provider: local`, never call Shortcut; use Manual mode for ordinary selectors and local task markdown
     - **Draft reference mode** if it is a single token matching `^draft\d{2}$`; resolve it to `<task-root>/draftNN/task.md`, then handle it exactly like Task markdown path mode
     - **Task markdown path mode** if it is a single existing path ending in `.md` or `.markdown`
     - **Manual mode** otherwise
   - if the project or required selector is missing, ask the user to use:
     ```text
     /taskit
     /taskit <project>
     /taskit <project> <task name>
     /taskit <project> <story_id>
     /taskit <project> <story_id> --base <full-base-branch-or-ref>
     /taskit <project> <path-to-task.md>
     /taskit <project> draftNN
     ```

2. **Resolve and validate project:**
   - derive `<task-root>/` from the selected project's registered checkout using `task-resolution.md`
   - if the project is not registered, tell the user to add it to `$STOW_DIR/.ai/projects.yml`
   - if the registered task root does not exist, create it and initialize it as a Git repository before creating the task folder
   - if the task root exists without a `.git` file or directory, initialize it as a Git repository before creating the task folder

3. **Resolve task name and slug:**
   - **Manual mode:** use the remainder as the task name
   - **Shortcut mode for `task_provider: shortcut` projects:** call `mcp__shortcut__stories-get-by-id` with the story ID; use the story's `name` as the task name and the story's `description` as the body. If the call fails or the story is missing, stop and report the error.
   - **Local/manual mode for `task_provider: local` projects:** do not call Shortcut, even if a selector is numeric or a task file contains Story details.
   - **Draft reference mode:** resolve `draftNN` to `<task-root>/draftNN/task.md`, then follow Task markdown path mode.
   - **Task markdown path mode:** read the existing task file and resolve its optional Feature membership before deriving a name. For a `task_provider: shortcut` project whose first section named exactly `# Story details` has non-empty `Name:`, resolve epic state through the existing `Epic:` or the epic continuation below; use Shortcut conversion unless that continuation selected local conversion. Otherwise use Local task-file conversion. For local conversion, use a non-empty `Name:` from the first `# Story details` section when present; otherwise ignore the Feature metadata line and derive the task name from the first meaningful heading outside that section or the first non-empty non-metadata content line. If no useful name can be derived, ask the user for a task name. Projects with `task_provider: local` always use this local path even when `Epic:` is present.
   - slugify the task name:
     - lowercase everything
     - replace spaces with `-`
     - remove characters except letters, numbers, and `-`
     - collapse repeated separators into a single `-`
     - trim leading and trailing `-`
     - example:
       - `Create budget tracking app` → `create-budget-tracking-app`
       - `Create budget: tracking app!` → `create-budget-tracking-app`

4. **Build the task folder name:**
   - **Manual mode:** `{local_id}-{slug}` where `local_id` is the next zero-padded 4-digit local task ID for this project
     - choose `local_id` by scanning first-level folders under `<task-root>/` matching `^\d{4}-`, then using one greater than the highest existing local ID; if none exist, start at `0001`
     - ignore `draftNN` folders and Shortcut story ID folders when assigning local IDs
     - example: `0004-create-budget-tracking-app`
   - **Shortcut mode:** `{story_id}-{slug}`
     - example: `147831-toast-prepare-by-time-kitchen-ticket-time`
   - **Task markdown path mode with resolved Shortcut conversion:** after creating the Shortcut story, use `{created_story_id}-{slug}` using the created story's returned `id` and `name`
     - example: `147831-toast-prepare-by-time-kitchen-ticket-time`
   - **Task markdown path mode using Local conversion:** use Manual-mode local sequential naming `{local_id}-{slug}`

5. **Create or update the folder and file:**
   - **Manual and Shortcut modes:** create directory:
     ```text
     <task-root>/<folder-name>
     ```
   - **Manual and Shortcut modes:** create file:
     ```text
     <task-root>/<folder-name>/task.md
     ```
   - **Task markdown path mode:** do not create a new task file. Rename the existing task folder to the resolved folder name:
     ```text
     <task-root>/<story_id-or-local-id>-<slug>
     ```

6. **Write the initial file contents:**
   - **Manual mode:**
     ```md
     # Context
     ```
   - **Shortcut mode:**
     ```md
     # Context

     {story_description}
     ```
     - If the story description is empty, write only `# Context` with no body.

7. **Return the created or updated path clearly:**
   - show the full task folder path
   - show the full `task.md` path
   - in Task markdown path mode, show the old and new task folder paths; if Shortcut conversion happened, also show the created Shortcut story ID and URL

8. **Set up the development branch (`task_provider: shortcut` projects, Shortcut mode only):**
   - This step runs only for registered ordinal-workspace projects whose registry entry has `task_provider: shortcut` and only in Shortcut mode. Skip for `task_provider: local` projects and Manual mode.
   - Each registered project has a code root with ordinal workspaces under it:
     ```text
     <code-root>/1st/
     <code-root>/7th/
     <code-root>/28th/
     ```
   - Choose the workspace using the "Selecting a workspace" rules in
     [`~/.ai/skills-shared/components/task-resolution.md`](../components/task-resolution.md).
   - Generate the branch name manually from the Shortcut story name:
     ```text
     mikhail/sc-{story_id}/{shortcut_story_name_slug}
     ```
     - Always use `mikhail` as the branch prefix, regardless of story owner.
     - Build `shortcut_story_name_slug` by slugifying the current Shortcut story `name` with the slug rules from step 3.
     - If the story was just fetched or created in this command, use that returned story `name`.
     - If the command is setting up a branch for an existing task folder, fetch the story first with the shared Shortcut CLI and use the returned `name`:
       ```bash
       ruby ~/.pi/agent/extensions/shortcut/scripts/shortcut.rb get-story <story_id>
       ```
     - Do not use the task folder suffix, `# Story details` local name, draft name, or any other local task title for the branch slug. Local task folders can drift from Shortcut titles; the branch slug must match Shortcut's Git Helper name.
     - Do NOT call `mcp__shortcut__stories-get-branch-name` — the MCP returns incorrect names (triple dashes, truncation).
   - Read and follow [`../components/task-branch-config.md`](../components/task-branch-config.md) completely using the resolved Task folder, selected workspace, generated branch name, and optional exact `base_ref`.
   - Apply only its **Shortcut Task branch setup** rules. This step does not record local-provider Git metadata.

9. **Continue to Workit:**
   - run this step only after all applicable Taskit work completes successfully
   - derive the numeric task ID from the final task folder prefix
   - preserve the normalized project and task ID; when an ordinal workspace was selected, preserve its session alias (for example, project `shaka_gtm` with workspace `1st` becomes `shaka_gtm1`)
   - with an active automatic-handoff authorization, treat the user's original exact bare `go-non-stop` or `2` choice as an explicit Workit invocation, then read and follow `../workit/SKILL.md` immediately as `/workit <resolved-project-or-session> <task_id> non-stop`; do not display an intermediate menu
   - otherwise show:

     ```text
     What's next?

     - workit / 1 — create the Task branch and implementation plan, then choose Workit or Autoimplement
     - workit non-stop / 2 — create the Task branch, plan, and implement entirely with Workit
     ```

   - if the next user message is exactly `workit` or `1`, treat it as an explicit Workit invocation; read and follow `../workit/SKILL.md` immediately as `/workit <resolved-project-or-session> <task_id>`
   - if the next user message is exactly `workit non-stop` or `2`, treat it as `/workit <resolved-project-or-session> <task_id> non-stop` and follow Workit immediately
   - do not invoke Workit for any other reply, after failed or incomplete Taskit work, or before the user chooses

## Task markdown path mode

This mode converts an existing task file according to both the selected project's `task_provider` and the file contents. The provider is checked first; only `task_provider: shortcut` projects may enter the Shortcut epic continuation or create a Shortcut story.

### Shortcut conversion format

For a project with `task_provider: shortcut`, Shortcut conversion requires a first-level section named exactly:

```md
# Story details
```

Inside that section, before the next first-level heading, it must have a non-empty
`Name:` line. An existing `Epic:` may provide the epic immediately:

```md
Name: My Shortcut story title
Epic: 123
```

`Epic` may be either a numeric epic ID or a Shortcut epic URL containing `/epic/<id>/`.
Draftit no longer writes it.

Example:

```md
# Story details

Name: Create lead enrichment polling
Epic: https://app.shortcut.com/workspace/epic/123/epic-name

# Context

Build polling for enriched Clay data.

# Acceptance Criteria

- Data is retrieved safely
- Errors are surfaced clearly
```

If the project has `task_provider: local`, never call Shortcut regardless of file
contents. For `task_provider: shortcut` projects, a missing section or missing
`Name:` uses Local task-file conversion.

### Missing epic continuation

For a `task_provider: shortcut` project with `Name:` but without `Epic:`, make no
file, Shortcut, folder, branch, or inventory change. Preserve the conversion and
ask the user for a Shortcut epic or local conversion.

Infer the selection from normal language. Continue when the reply unambiguously
selects one Shortcut epic or local conversion. Normalize a selected epic to its
numeric ID. If the reply is ambiguous, ask for clarification without ending the
continuation.

Do not add an epic command-line argument or persist active epic state. The
preserved current-conversation continuation is the only source.

### Description extraction for Shortcut conversion

Do not send the `# Story details` section to Shortcut.

Send all remaining markdown after removing the entire `# Story details` section as the Shortcut story description. Preserve the remaining markdown exactly as much as practical, including headings and spacing, except for this duplicate-title cleanup:

- if the description starts with `# Context`, followed immediately by a second-level heading;
- slugify that heading and the parsed `Name:` using the rules in step 3;
- when the two non-empty slugs match, remove the second-level heading and one following blank line;
- until the next first- or second-level heading, promote every nested heading by one level so removing the wrapper does not skip a heading level;
- do not remove or promote matching headings anywhere else in the description.

This handles local drafts whose task-name heading would repeat the Shortcut story title above the description. Use the cleaned markdown as the Shortcut description. After the Shortcut story is created successfully, apply the same removal and heading promotion to the local `task.md` before renaming its folder so both copies remain aligned.

For the example above, send:

```md
# Context

Build polling for enriched Clay data.

# Acceptance Criteria

- Data is retrieved safely
- Errors are surfaced clearly
```

### Create Shortcut story

Only for Shortcut conversion, use the shared Shortcut Ruby CLI, not MCP, to create the story:

```bash
ruby ~/.pi/agent/extensions/shortcut/scripts/shortcut.rb create-story '<json>'
```

Important: pass the JSON payload string directly as the CLI argument. Do **not** pass a path to a JSON file; the CLI will treat the path text itself as JSON and fail.

The JSON must contain only:

```json
{
  "name": "<Name from Story details>",
  "epic_id": 123,
  "description": "<markdown after Story details>"
}
```

The Shortcut CLI adds the default team/workflow/state.

When the epic came from the continuation, only after the Shortcut story is
created successfully add `Epic: <normalized-id>` immediately after `Name:` in
the first `# Story details` section. Then apply the existing duplicate-title
cleanup and folder rename. Do not write the epic when story creation fails.

### Local task-file conversion

When `# Story details` or `Name:` is absent, or the missing epic continuation selected local conversion, do not call Shortcut. Convert the existing folder into a local task folder:

- use a non-empty `Name:` from the first `# Story details` section when present
- otherwise ignore the Feature metadata line and derive the task name from the first meaningful heading outside `# Story details` or the first non-empty non-metadata content line in `task.md`
- if the only useful text is metadata, `# Context`, or the file is otherwise empty, ask the user for a task name
- rename the existing task folder to local sequential naming:

```text
<NNNN>-<slugified-derived-task-name>
```

Do not modify `task.md` contents during local conversion unless the user explicitly asks.

### Rename task folder

For Shortcut conversion, after the story is created, rename the existing task folder to use Shortcut-origin naming:

```text
<created_story_id>-<slugified_created_story_name>
```

For Local task-file conversion, rename the existing task folder to use local sequential naming:

```text
<NNNN>-<slugified-derived-task-name>
```

Safety rules before renaming:

- draft references must resolve to an existing `<task-root>/draftNN/task.md`
- the provided markdown path must exist
- the file must be named `task.md`
- the file must be inside `<task-root>/`
- the parent task folder must be directly under `<task-root>/`
- the target folder must not already exist
- do not overwrite anything
- use a no-clobber rename shape for local draft conversion, e.g. `test ! -e <task-root>/<target> && mv -n <task-root>/draftNN <task-root>/<target>`

After successful rename, the task file path becomes:

```text
<task-root>/<story_id-or-local-id>-<slug>/task.md
```

For a featured `env` draft, after the successful rename replace the validated
`- [draftNN](../draftNN/task.md)` entry with
`- [<task-folder>](../<task-folder>/task.md)`, then re-read both files and verify
the Feature reference and inventory agree. Do not modify the Feature reference
or any other `task.md` contents in this mode unless the user explicitly asks for
that in a later request, Taskit records an epic supplied by its continuation, or
the duplicate-title cleanup for Shortcut conversion applies.

## Important Notes

- Manual and Shortcut modes are create-only; do not modify existing task folders or files in those modes
- Task markdown path mode may rename the existing task folder after Shortcut or local conversion. It may update `task.md` when the user resolves a deferred decision through the active gate. After successful Shortcut creation it may also record an epic supplied by the continuation and apply the defined duplicate-title cleanup, but must not otherwise modify `task.md` contents unless explicitly requested.
- Preserve the original task name text only for slugification input; folder name uses the slugified form
- Local task IDs use zero-padded 4-digit IDs (`0001`, `0002`, ...). To choose the next local ID, scan first-level task folders under `<task-root>/` matching `^\d{4}-`, then use one greater than the highest existing local ID; if none exist, start at `0001`. Ignore `draftNN` folders and Shortcut story ID folders when assigning local IDs.
- If the generated folder already exists, stop and ask the user how to proceed rather than overwriting anything
- Do not register projects automatically; create a missing task root only for an already registered project
- Do not add extra files except `config.json` when this Shortcut branch-setup step owns its creation
- Do not add extra sections to `task.md`
- For implementation-oriented tasks, later planning should use TDD where it makes sense, with specs focused on edge cases, boundaries, regressions, and acceptance criteria rather than only happy paths
- Do not auto-use this skill without an explicit `/taskit` command, a shown exact bare continuation reply, or an authorized automatic handoff from Grillme or Draftit
- Step 8 branch setup applies only to registered ordinal-workspace projects with `task_provider: shortcut` in Shortcut mode. `task_provider: local` projects and Manual tasks do not touch git automatically.
- Feature support is optional and env-only; unfeatured Taskit behavior stays unchanged.
