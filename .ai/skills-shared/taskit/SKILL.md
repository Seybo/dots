---
name: taskit
description: >-
  Create a local task from a name, draft or task file. For registered Linear projects,
  import an issue or convert a draft with an optional Shaka handoff. Infer the project
  from the current checkout when omitted. Taskit does not set up code branches.
  Command-only skill. In Pi, invoke via /skill:taskit; /taskit is also
  accepted where that alias is exposed.
disable-model-invocation: true
---

# Taskit

When the target project's code checkout is known, read and apply
`development_principles.md` from its root before preparing the task. If the file
is absent, continue without it. Do not ask for a workspace just for this check.

This is a command-only skill.

## Invocation

In Pi, use either:

```text
/skill:taskit
/taskit
/taskit <project>
/taskit <project> <task name>
/taskit <project> <linear-identifier-or-url>
/taskit <project> <path-to-task.md>
/taskit <project> draftNN
/taskit <project> draftNN --parent <linear-identifier-or-url>
```

Use the first token as the project only if it matches a registered project or
session alias. Otherwise infer the project from the current checkout and use
all arguments as the selector. Preserve spaces in manual names.

```text
/taskit acme_store Create budget tracking app
/taskit acme_store ../_tasks/draft01/task.md
/taskit acme_store draft01
/taskit draft01                 # infer project from cwd
/taskit Switch to tmuxinator    # infer project from cwd
```

Do not auto-use this skill from a general task-management request. Wait for the explicit slash command, a shown exact bare continuation reply, or an authorized automatic handoff from Grillme or Draftit. In an active menu, the shown number is equivalent to its keyword for the preserved draft.

## Project and provider resolution

Read [task-resolution.md](../components/task-resolution.md). Resolve the project,
task root and any selected workspace using `$STOW_DIR/.private/projects.yml`. If the
project cannot be resolved, ask for a registered project. Never register a project
or create a code checkout. Do not infer a task from a branch. Reject `--base`;
Taskit never creates or switches code branches.

- `task_provider: local` (default): use the local workflow below. Reject `--parent`.
- `task_provider: linear`: follow the Linear route, including its rules for
  `--parent`. Do not fall back to local creation.

For both providers, `draftNN` matches `^draft\d{2}$` and resolves to
`<task-root>/draftNN/task.md`. A single existing path ending in `.md` or
`.markdown` selects file conversion. Before mutation, require an existing
`task.md` whose parent folder is directly under the selected task root.
Apply the Feature and deferred-decision rules below.

Create a missing task root only for a registered project. Initialize it as a Git
repository if it has no `.git` file or directory. This is task storage, not the
code checkout.

An automatic-handoff authorization lasts only while Taskit proceeds without user input. Before any prompt or failure stop, end the authorization. If Taskit later resumes from that prompt, finish with the normal continuation menu rather than resuming automatic mode.

## Implementation handoff in T3 Code

After a continuation below authorizes implementation, check `T3CODE_THREAD_ID`. If it is unset or empty, follow the existing in-chat handoff below. Otherwise, do not run the implementation skill in this chat:

1. Resolve the implementation checkout through `task-resolution.md`. Keep an explicitly selected workspace. Otherwise, for an ordinal project, look up the current T3 checkout's ordinal name in that project's optional `t3_implementation_routes` map in `$STOW_DIR/.private/projects.yml` (for example, `1st: 3rd`). Apply one route, or use normal workspace resolution when none matches. If the selected destination is unusable, stop without choosing another checkout.
2. Use the final `task.md`'s `Name:` as the thread title, or the resolved local task name if the file has no `Name:`. If the handoff has a verified Linear identifier, prefix the name with `[<issue ID>] `.
3. Build the initial prompt starting with the chosen `/skill:workit` or `/skill:shaka` invocation. For Workit, pass the project or session alias for the **destination** checkout, the numeric task ID, and `non-stop` when authorized. For Shaka, use the same work item and context as below. Include the absolute final `task.md` and destination checkout paths, plus the verified Linear issue and exact tracker branch name for a Linear handoff.
4. When the destination is the current T3 checkout, use `create_threads` with one thread and the prepared title and prompt. Otherwise, use T3's `t3_project_list` (discover it through the host if deferred) to find the project whose canonical `workspaceRoot` exactly matches the destination checkout. Stop if there is no unique exact match; the CLI can resolve a checkout path to a different project. Read `instanceId` and `model` from `t3 thread configure --json "$T3CODE_THREAD_ID"`, then run `t3 thread start --json --provider "$provider" --model "$model" --title "$title" "$project_id" -` with the matched T3 project ID and the prompt on stdin. Do not pass worktree or branch flags, wait for implementation, or grant extra approvals.
5. Report the returned thread link. For a CLI launch, use `[Open implementation thread](t3-thread://v1/<threadId>)` with the full returned `threadId`, including `mcp:`. If the tool is unavailable or launch fails, report the blocker and stop without implementing here.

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

For draft and file conversions, inspect `task.md` before any state change.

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

For `task_provider: linear`, follow this route instead of the local workflow.
Do not infer an issue from a branch or treat a numeric selector as a Linear issue.

1. Resolve the explicit/inferred registered project through `task-resolution.md`.
   Accept a full identifier (`ACME-123`), Linear issue URL, `draftNN`, or existing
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
   existing identity and saved metadata; never create another issue. Do not set
   up a branch or continue to Workit.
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
   Exact bare `shaka` or `1` selects the continuation. Apply the T3 Code handoff
   above when applicable; otherwise load the installed external Shaka skill and
   follow its existing invocation workflow. In either case pass the
   existing issue URL/identifier as the work item plus exact `branchName` and local
   `task_path` as context. Resolve the checkout through task-resolution; ask for
   the workspace when it cannot be inferred. Shaka owns claim and branch setup,
   including its `--branch` tracker input and any installed personal override.
   Do not create a duplicate issue, start Workit, invent a branch name, or modify
   the shared Shaka package. Any other reply ends this continuation.

Examples:

```text
/taskit acme_store ACME-123
/taskit acme_store https://linear.app/acme/issue/ACME-123
/taskit acme_store draft01
/taskit acme_store draft01 --parent ACME-503
```

## Local workflow

1. **Resolve the task name.** If the selector is missing, ask for a name, `draftNN` or a task file.
   - For a draft or file, use a non-empty `Name:` in the first `# Story details`
     section. Otherwise ignore the Feature metadata line and use the first meaningful
     heading outside that section or the first non-empty non-metadata content line.
     If only metadata or `# Context` is present, or the file is empty, ask for a name.
   - Otherwise use the selector as a manual name, even when numeric. Never call a tracker.
2. **Choose the folder name.** Lowercase the name, replace spaces with hyphens,
   remove characters other than letters, numbers and hyphens, collapse repeated
   hyphens and trim leading and trailing hyphens. Use this slug only for the folder.
   Scan first-level directories matching `^\d{4}-` under `<task-root>/`. Use the
   next ID after the highest, padded to four digits, starting at `0001`.
   Example: `Create budget: tracking app!` → `0004-create-budget-tracking-app`.
3. **Create or convert.** Use `<task-root>/<local_id>-<slug>/`. If the target exists,
   stop and ask how to proceed. Never overwrite a folder or file.
   - Manual name: create the folder and only `task.md`, containing just `# Context`.
   - Draft or file: rename its existing folder without clobbering the target, e.g.
     `test ! -e <task-root>/<target> && mv -n <task-root>/draftNN <task-root>/<target>`.
     Verify the rename succeeded. Preserve `task.md` except for authorized
     deferred-decision edits or explicit user requests. For a featured draft,
     replace the validated inventory link and re-read both files to verify agreement.
   - Do not add sections or extra files. Workit owns local branch setup and metadata.
4. **Report** the full folder and `task.md` paths. For a rename, include the old folder path.
5. **Continue to implementation:**
   - run this step only after all applicable Taskit work completes successfully
   - derive the numeric task ID from the final task folder prefix
   - preserve the normalized project and task ID; when an ordinal workspace was selected, preserve its session alias (for example, project `acme_store` with workspace `1st` becomes `acme_store1`)
   - with an active automatic-handoff authorization, treat the user's original exact bare `go-non-stop` or `2` choice as an explicit Workit invocation, then apply the T3 Code handoff above when applicable, or read and follow `../workit/SKILL.md` immediately, as `/workit <resolved-project-or-session> <task_id> non-stop`; do not display an intermediate menu
   - otherwise show the menu below. Include the Shaka option after converting a draft or task file, not after creating an empty task from a name.

     ```text
     What's next?

     - workit / 1 — start the task, planning if needed and pausing between steps
     - workit non-stop / 2 — start the task, planning if needed and continuing between steps
     - shaka / 3 — implement the local task with Shaka
     ```

   - for the exact choices below, use the T3 Code handoff above when applicable instead of invoking the skill in this chat
   - if the next user message is exactly `workit` or `1`, treat it as an explicit Workit invocation; read and follow `../workit/SKILL.md` immediately as `/workit <resolved-project-or-session> <task_id>`
   - if the next user message is exactly `workit non-stop` or `2`, treat it as `/workit <resolved-project-or-session> <task_id> non-stop` and follow Workit immediately
   - when the Shaka option was offered and the next reply is exactly `shaka` or `3`, load the trusted installed Shaka skill and follow its normal workflow in this chat. Pass the exact resulting `task.md` path as the work item and resolve the checkout through `task-resolution.md`, using the selected workspace if known.
   - do not start implementation for any other reply, after failed or incomplete Taskit work, or before the user chooses

For implementation tasks, use TDD in later planning where appropriate. Cover
boundaries, regressions and acceptance criteria, not just happy paths.
