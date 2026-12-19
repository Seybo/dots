---
name: workit
description: >-
  Start work on an existing task folder under a registered project's task root.
  Reads the task's task.md and proceeds with the work it describes.
  Can infer the project and task/story ID from the current git branch.
  Supports single-step and non-stop modes.
  Command-only skill. In Pi, invoke via /skill:workit; /workit is also
  accepted where that alias is exposed.
---

# Workit

This is a command-only skill.

## Invocation

In Pi, use either:

```text
/skill:workit
/workit
/workit <project-or-session> [task_id]
/workit <project-or-session> [task_id] --base <full-base-branch-or-ref>
/workit <project-or-session> [task_id] step <step_number>
/workit <project-or-session> [task_id] non-stop
```

With no arguments, infer the project from the current git checkout; if a Shortcut story ID can also be inferred from the branch, use it, otherwise list recent tasks for the inferred project.
With one token, treat it as `<project-or-session>` only when it matches a registered task project or registered session alias; otherwise infer `<project>` from the current working directory and treat the token as the task identifier.
With `<project-or-session> <task_id>`, treat the first token after `/workit` as the project name or registered session alias and the second token as the task identifier — must be **digits only**, matching either:

- a **Shortcut story ID** (e.g. `147831`)
- a **local sequential task ID** (e.g. `0003`)

The identifier is matched as a prefix of the task folder name. Passing `147831` finds a folder like `147831-toast-prepare-by-time`. Passing `0003` finds `0003-bootstrap-ruby-sqlite-app`.

`--base <full-base-branch-or-ref>` is an optional stacked-branch setup argument. It tells `/workit` to create or verify the task branch from that exact base branch/ref. Do not infer a base from a numeric parent task/story ID.

Step mode adds a trailing `step <step_number>` clause. It executes exactly one existing `steps.md` step and then stops without committing. The step number must be digits only.

Non-stop mode adds a trailing `non-stop` clause. It runs the remaining work without pausing between steps. It does not skip required reviews or decisions. Stop for a blocker, required scope or plan change, failed check that cannot be resolved safely, or completion.

Examples:

```text
/workit
/workit shaka_gtm
/workit shaka_gtm1 147831
/workit shaka_gtm 147831
/workit my_health 0003
/workit 0003      # project inferred from cwd when possible
/workit shaka_gtm1 147831 step 2
/workit 0003 step 1
/workit shaka_gtm1 147831 non-stop
/workit 0003 non-stop
```

Do not auto-use this skill from a general "work on this task" request. Wait for the explicit slash command. That invocation authorizes the deterministic new local Task branch creation defined by `task-branch-config.md` when the checkout is on a protected branch; it does not authorize switching to or replacing an existing branch.

## What it does

Locate an existing task folder under the selected project and read its `task.md`. Start clear, single-step tasks directly. Use `steps.md` for multi-step work or when the repository requires it.

In `step <step_number>` mode, `steps.md` must already exist and must contain parseable headings like `## Step 1: ...`. Execute only the requested step and stop. If the plan is missing, stale, ambiguous, or impossible to follow, report that instead of creating or changing it.

Companion to `/taskit` (which creates the folder). `/workit` consumes folders that `/taskit` produced.

## Project and branch resolution

Resolve `<project>`, the task/story ID, the code working directory, and the workspace
using the shared rules in
[`~/.ai/skills-shared/components/task-resolution.md`](../components/task-resolution.md).
Read that file whenever any of these must be inferred or normalized. `<project>` resolves to two
locations: the derived `<task-root>/` (where `task.md` lives) and the code working
directory (see the shared registry's mapping). Registered session
aliases such as `shaka_gtm1`, `shaka_gtm7`, and `shaka_trp28` normalize to their task project
and select the matching ordinal workspace. Applied to `/workit`:

- With no arguments, infer `<project>` from the current working directory and infer the task/story ID from the current branch when possible; if the project is inferred but no task/story ID is found, keep the normal recent-task picker.
- With `/workit <project-or-session>`, infer only the task/story ID from the current branch
  when possible; if none can be inferred, keep the normal recent-task picker.
- With `/workit <task_id>`, when the token is not a registered task project or registered session alias, infer `<project>` from the current working directory and use the token as the task/story ID.
- With `--base <full-base-branch-or-ref>`, preserve the base ref exactly for branch setup/verification. Do not treat it as a task selector.
- An inferred story ID is used as the same prefix-matched task identifier as an
  explicit `<task_id>`.
- If `/workit` has no arguments and the project cannot be inferred, ask the user to pass it explicitly.

## Instructions

1. **Parse command arguments:**
   - detect and remove an optional `--base <full-base-branch-or-ref>` pair before resolving `<project>` / `<task_id>`; call the value `base_ref` when present; reject `--base` without a following value
   - detect and remove an optional trailing `step <step_number>` clause before resolving `<project>` / `<task_id>`; validate `<step_number>` with `^[0-9]+$`; call this `step_mode` when present
   - detect and remove an optional trailing `non-stop` clause before resolving `<project>` / `<task_id>`; call this `non_stop_mode` when present
   - reject commands that combine `step <step_number>` and `non-stop`; these modes are mutually exclusive
   - if there are no tokens after `/workit`, infer `<project>` from the current checkout and infer `<task_id>` from the current branch when possible; if no story ID can be inferred, leave `<task_id>` missing
   - if there is exactly one token after `/workit`:
     - if the token matches a registered task project or registered session alias, treat it as `<project>` or a registered session alias and try to infer `<task_id>` from the current branch; if no story ID can be inferred, leave `<task_id>` missing
     - otherwise infer `<project>` from the current working directory and use the token as `<task_id>`
   - if there are two tokens after `/workit`:
     - extract `<project>` or a registered session alias as the first token after `/workit`
     - extract `<task_id>` as the second token
   - if `<project>` is missing, ask the user to use:
     ```text
     /workit
     /workit <project-or-session> [task_id]
     ```
   - if `<task_id>` is present, validate that it matches `^\d+$` (digits only); otherwise ask the user to pass a Shortcut story ID or local sequential task ID such as `0003`
   - if `<task_id>` is missing, continue through project validation, then list recent tasks as described below
   - if `base_ref` is present, keep it as a full Git branch/ref string for branch setup; do not resolve it through task folders or Shortcut

2. **Resolve and validate project:**
   - normalize any registered session alias using the shared task-resolution rules; its trailing
     number selects the matching ordinal workspace (`shaka_trp28` → `28th`)
   - derive `<task-root>/` from the normalized project's registered checkout using `task-resolution.md`
   - never treat a session alias as a task-root name; session aliases only select workspaces
   - if the project is not registered, tell the user to add it to `$STOW_DIR/.ai/projects.yml`
   - if its task root does not exist, report that no tasks have been created for the registered project
   - do not create project folders automatically
   - resolve the code working directory from the shared project registry; this is the only
     place where implementation work should happen:
     ```text
     <registered-code-root>/<ordinal-workspace>/
     ```
   - Choose the workspace using the "Selecting a workspace" rules in
     [`~/.ai/skills-shared/components/task-resolution.md`](../components/task-resolution.md).
     Do not fail if the resolved code working directory does not exist — just do not assume it.

3. **If no task identifier was provided, offer recent tasks:**
   - list the 10 most recently created task folders under `<project_root>`
     - prefer filesystem creation/birth time when available
     - if creation time is unavailable, fall back to modification time, then folder name ordering
   - include each task's selection number, folder name, and useful Task title from `task.md` when available: ignore the Feature metadata line, prefer non-empty `Name:` from the first `# Story details` section, then use the first meaningful heading outside that section or first non-empty non-metadata line
   - ask the user which task to work on
   - accept the user's reply as either:
     - a displayed selection number (`1`-`10`)
     - a digits-only task identifier / prefix
   - after the user replies, resolve the selected task and continue with the next step
   - if there are no task folders under the project, stop and say none were found; suggest `/taskit`

4. **Locate the task folder:**
   - glob `<project_root>/<task_id>*` to find matching task folders (prefix match), unless the user chose a displayed selection number from the recent-tasks list
   - exactly one match expected:
     - **zero matches:** stop and report that no task folder starts with `<task_id>` under the project
     - **multiple matches:** stop and ask the user to disambiguate, listing the matches
   - confirm the matched folder contains `task.md`; if not, stop and report the missing file

5. **Load the task:**
   - inspect only the first line of `<task_folder>/task.md`; when it is the exact optional Feature reference from `task-resolution.md`, load the linked Feature before `task.md`, then read the complete `task.md` once
   - use Feature goal, scope, and shared constraints as background; let `task.md` and `steps.md` win conflicts and do not treat the Feature inventory as implementation requirements
   - when the first line is not the exact Feature reference, read the complete `task.md` once with no Feature lookup
   - any project-level `CLAUDE.md` in the project root or current working directory will be picked up automatically by the agent — do not re-read it as a separate step unless asked
   - do not modify `task.md` unless the user asks you to

6. **Verify/setup the development branch before planning or implementation:**
   - before planning or making any production code, docs, bin, config, schema, or spec changes in the code working directory, check the current branch with:
     ```bash
     git -C <code-working-directory> branch --show-current
     ```
   - **Treat `main` and `master` as protected except for the `env` project and registered projects whose project key starts with `my_`.** Never plan or edit on a protected branch; the provider-specific setup below must first select the Task branch.
   - Read and follow [`../components/task-branch-config.md`](../components/task-branch-config.md) completely before branch/config setup.
   - For registered workspace tasks whose registry entry has `task_provider: shortcut`, fetch the Shortcut story and generate `mikhail/sc-{story_id}/{shortcut_story_name_slug}` from its current `name`. Do not use the task folder suffix. Apply the shared component's **Shortcut Task branch setup** rules with the resolved Task folder, selected workspace, generated branch name, and optional exact `base_ref`.
   - For `task_provider: local`, never fetch Shortcut stories. Apply the shared component's **Local Task setup** rules with the resolved Task folder, checkout, and optional exact `base_ref`. On a protected branch, continue automatically through its safe new-branch path without asking for another approval.
   - On the verified checkout, inspect staged, unstaged, and untracked changes before editing or resuming. Call out changes you cannot account for from this task and wait for the user to confirm whether to take ownership, even in `non-stop`. Do not change the unfamiliar files or their staging state while waiting. Resolve changes the user does not want Workit to own before proceeding; do not silently filter them out of the task diff.

7. **Choose the direct or planned path:**
   - if `task.md` has no actionable instructions, ask what the user wants done
   - inspect the relevant implementation and repository rules. Follow an existing `steps.md`. If none exists, create one only for multiple reviewable steps or when the repository requires a plan. This rule applies to all registered projects
   - in `step_mode`, require an existing plan and never change it. If it is missing, stop and say to establish a plan before using `step N`
   - ask about unresolved choices that materially affect the result. For clear, single-step work without a plan requirement, proceed directly without writing `steps.md` or launching a plan validator. If the work grows into multiple steps, pause before expanding it and plan the remaining work
   - before writing or updating `steps.md`, inspect existing implementation patterns relevant to the task:
     - for services, read nearby services with similar names, responsibilities, or folder structure
     - for CLIs/commands, read adjacent command parsers and bin wrappers
     - for APIs/integrations, read existing API clients, retry/error handling, request/response objects, and specs for the same or adjacent provider
     - for schemas/migrations, read nearby migrations, schema specs, timestamp/id conventions, and application code that writes those tables
     - for artifacts/state/docs, read existing artifact path helpers, state layout, operator-facing skill docs, and reporting templates
   - reflect the discovered patterns in `steps.md` with concrete behavior, not vague references such as "match existing behavior" or "be consistent"; write the actual rule to follow
   - if existing implementations disagree or contain flaws, mention the inconsistency in `steps.md` and propose whether the task should update all files sharing that pattern, defer a follow-up, or intentionally keep the local behavior different; do not silently choose a one-off pattern
   - derive the plan from `task.md`; update an existing plan only when it needs correction or better implementation slices, and never in `step_mode`
   - write `steps.md` using simple, precise technical language
   - structure `steps.md` as gradual, reviewable implementation slices; each step should leave the repo in a working state
   - every `## Step N` must be an implementation slice expected to change repository files
   - do not create numbered steps for final verification, reporting, staging, committing, or baseline checkpoints; put focused checks inside the implementation step they validate because Workit owns final review, full checks, staging, and reporting
   - use parseable step headings for every step:
     ```md
     ## Step 1: Short title
     ## Step 2: Short title
     ```
     The canonical step parser is `^## Step ([0-9]+)\b`.
   - when the task has testable behavior, use TDD where it makes sense: write or update failing specs for each implementation slice before changing production code, then implement until they pass
   - focus specs on edge cases, boundaries, regressions, and acceptance criteria rather than only happy paths
   - start with the smallest deterministic/local behavior and slowly add complexity, edge cases, persistence, integration, and docs
   - preserve existing logic/behavior as much as possible; do not add new features, new policy, theoretical fields, or imaginary scenario handling beyond the task scope
   - when adding schema, commands, config, APIs, artifacts, or persisted fields, include only what is grounded in `task.md`, current docs, or existing implementation behavior; do not add speculative/provenance/convenience fields unless the task explicitly asks for them or existing runtime behavior requires them
   - boolean fields must be named with an `is_` or `has_` prefix (prefer `is_` when natural), must be `NOT NULL`, and must have an explicit default value
   - fix real bugs discovered in existing logic when they block correctness or violate documented behavior
   - actively notice and capture useful improvements, validations, edge-case handling, and behavior changes; if they are not already in the task/current implementation, keep them out of the implementation and propose them to the user as a separate follow-up conversation before doing that work
   - keep the plan aligned with the task's acceptance criteria and non-goals
   - after creating `steps.md`, or after making substantive updates to an existing `steps.md`, start one fresh isolated Pi process from the code working directory with no session, context files, skills, extensions, or prompt templates and only the read tool:
     ```bash
     pi -p --no-session --no-context-files --no-skills --no-extensions --no-prompt-templates --tools read --model "$PI_PROVIDER/$PI_MODEL" --thinking "$PI_REASONING_LEVEL" "Read <task_folder>/task.md, <task_folder>/steps.md, and $HOME/.ai/rules/development-principles.md. Validate the plan against the Task and every development principle. Report only substantive objections, suggestions, and questions that could change implementation correctness, scope, simplicity, or maintainability. Do not edit files, run commands, report style or nits, or add speculative complexity. Return exactly 'All clear' when there are no findings."
     ```
   - capture the complete validator output; if the process fails, stop and report the failure instead of continuing with an unvalidated plan
   - assess every validator finding in the main Workit agent against the Task, relevant code patterns, and the development principles:
     - apply accepted, unambiguous, in-scope findings directly to `steps.md`
     - reject invalid, speculative, conflicting, or out-of-scope findings with a short reason
     - keep only questions that require a user decision before implementation
     - do not modify `task.md`. If an accepted finding or a user decision materially changes the plan's scope, behavior, or approach, validate the revised `steps.md` before implementing it. Do not rerun for wording or clarifications that leave the plan unchanged in substance
   - present the plan path, validation result, and main-agent assessment concisely; report only the substance, never the full validator transcript, full plan, or plan diff
   - when there are no findings, show:
     ```text
     Plan: <full-steps.md-path>

     Validation: all clear
     ```
   - when there are findings, show only non-empty lines from:
     ```text
     Plan: <full-steps.md-path>

     Validation:
     - Applied: <substantive accepted changes>
     - Rejected: <substantive rejected findings and short reasons>
     - Open questions: <questions requiring the user>
     ```
   - if open questions remain, stop and ask them before implementation. Apply the answers to `steps.md`, validate substantive changes as required above, and present the concise final assessment
   - when validation and assessment are complete and no open questions remain, begin implementation without asking for blanket plan approval. Preserve the resolved project or session, task ID, and plan across turns

8. **Proceed with the task:**
   - work in the resolved code working directory
   - leave recognized staged checkpoints untouched. Staging alone does not establish ownership. Keep new Workit changes unstaged, and carry confirmed ownership forward when resuming this task
   - take responsibility for the whole unstaged diff, including untracked files, and for any staged changes you adopt. Verify adopted changes for correctness and consistency with the task, not just ownership. If they fall outside the task, resolve their disposition with the user before hand-back. Adoption does not authorize staging, unstaging, or discarding changes
   - work on what `task.md` describes, following `steps.md` incrementally when it exists
   - in `step_mode`, locate the exact requested section from `## Step N` up to before the next `## Step <number>` heading; read full `steps.md` for context but implement only that section
   - in `step_mode`, treat `steps.md` as frozen; if the step is missing, ambiguous, stale, impossible, or requires a plan change, stop and report instead of silently editing the plan
   - in `step_mode`, do not commit; leave code changes unstaged/uncommitted for the orchestrator, and report changes/checks/open questions/deviations before stopping
   - after each implementation step, including a direct single-step task, run the focused specs and linters needed for that slice. Report the changes, checks, open questions, and any deviations or findings
   - unless `non_stop_mode` is active, stop and ask the user to confirm before starting the next step; do not continue without explicit confirmation, even if the next step seems obvious or mechanical
   - in `non_stop_mode`, continue directly into the next remaining step unless a required decision, blocker, scope or plan change, or failed check requires a pause
   - if the user has questions, requests changes, or wants to adjust scope at a step boundary, handle that before proceeding
   - only `task.md` and `steps.md` define the work — do not read other files in the task folder (e.g. `next.md`, notes, drafts) as instructions unless `task.md` explicitly references them

9. **After completing implementation:**
   - use this completion path after direct work or after all planned steps are complete. In `step_mode`, stop after the requested step and its focused checks; do not run this completion path
   - re-read `task.md` and `steps.md` if present, and verify nothing was missed. Recheck ownership and resolve any new unfamiliar changes before final checks and review
   - before review, run the full project test suite and full lint suite when provided, along with applicable application, integrity, diff, and placeholder checks. Reuse results from focused checks if they already cover a full suite and their inputs have not changed
   - run the independent principles review once for the completed task, not after each step. Review the whole unstaged diff, including untracked files, and all staged changes that belong to the task, including checkpoints from earlier steps and adopted changes. Leave the index unchanged for review
   - start one fresh isolated Pi process from the code working directory with no session, context files, skills, extensions, or prompt templates, using the current Pi model and reasoning level. Substitute the task path and identify its staged changes in the prompt so the reviewer can inspect them with `git diff --cached` without reviewing unrelated staged changes
     ```bash
     pi -p --no-session --no-context-files --no-skills --no-extensions --no-prompt-templates --tools read,grep,find,ls,bash --model "$PI_PROVIDER/$PI_MODEL" --thinking "$PI_REASONING_LEVEL" "Read <task_folder>/task.md. Review all unstaged changes and untracked files, plus these staged changes that belong to the task: <describe changes or say none>. Check correctness and consistency with the task and $HOME/.ai/rules/development-principles.md. Do not edit files or change Git state."
     ```
   - capture and evaluate the complete review output; do not replace this process with a self-attestation or re-read ritual
   - reject suggestions that conflict with `task.md`, settled user decisions, supported behavior, or the development principles; record each rejection and its reason
   - after the review, verify that every unstaged file belongs to the active task and ask for permission to stage the implementation baseline unless the user has already explicitly authorized staging
   - stage only the active task's implementation changes; never stage unrelated repository changes
   - apply only agreed review suggestions after staging so review-driven changes remain unstaged for user inspection
   - rerun checks affected by accepted review changes, but do not recursively launch another reviewer
   - report what was done, the checks run, accepted review changes left unstaged, and rejected suggestions with reasons. Report an empty unstaged diff only after verifying it
   - separately propose all improvements, findings, validations, edge cases, follow-up tasks, and behavior changes you noticed but intentionally did not implement because they were outside the current task/current behavior

## Important Notes

- Do not auto-use this skill without the explicit `/workit` command
- Do not modify `task.md` content unless explicitly asked
- The task folder must already exist; if it doesn't, suggest the user run `/taskit` first
