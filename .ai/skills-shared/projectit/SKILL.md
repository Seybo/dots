---
name: projectit
description: >-
  Create an ordinal-workspace project for the task workflow. Creates its task
  repository, first code workspace and Git repository, tmuxinator layout, registry
  entry, and active-project entry. Command-only skill. In Pi, invoke via
  /skill:projectit; /projectit is also accepted where that alias is exposed.
disable-model-invocation: true
---

# Projectit

This is a command-only skill.

## Invocation

In Pi, use either:

```text
/skill:projectit help
/projectit help
/projectit <group> <name>
```

Example: `/projectit acme store` creates project `acme_store` with its own task repository and first code workspace:

```text
$DEV_ROOT/projects/acme/store/_tasks/
$DEV_ROOT/projects/acme/store/1st/
```

Additional workspaces use positive ordinals such as `2nd`, `7th`, and `28th`.
Tmux sessions use `<project-key><number>`.

Do not start this workflow from a general project-management request. Wait for the explicit slash command.

## Instructions

1. **Parse command arguments:**
   - if the only argument is `help`, show this help text and stop
   - require exactly two tokens: `<group> <name>`
     - require a safe lowercase group matching `^[a-z][a-z0-9_-]*$`; check it against the private registry in step 3
     - build `<project>` as `<group>_<name>`
   - otherwise stop and show:
     ```text
     /projectit <group> <name>
     ```

2. **Validate the name:**
   - `<name>` must be one safe lowercase path segment matching `^[a-z][a-z0-9_-]*$`
   - do not allow whitespace, `/`, `.`, `..`, or shell metacharacters
   - do not create `env`; it is the dotfiles infrastructure project
   - if invalid, stop and ask for a lowercase name such as `p1`, `budget_app`, or `notes`

3. **Resolve paths:**
   - read and follow `~/.ai/skills-shared/components/task-resolution.md`
   - require `DEV_ROOT`, `STOW_DIR`, and `MACHINE_NAME`. Verify `git -C "$STOW_DIR/.private" rev-parse --show-toplevel` before writing:
     - `squirrel`: `STOW_DIR` is `~/.dots`; the Git root must be `~/.dots/.private`.
     - `oma`: `STOW_DIR` is `~/.omadots`; the Git root must be `~/.omadots`. Never write to the pull-only `~/.dots`.
   - stop on an unknown machine, a path mismatch, or a missing `.private/projects.yml` or `.private/tmuxinator/` under `STOW_DIR`.
   - read `$STOW_DIR/.private/projects.yml`. Only accept a group listed in its top-level `project_groups`. Do not add a group automatically.
   - use `$DEV_ROOT/projects/<group>/<name>` as the code root. Its task root is `_tasks/` and its first workspace is `1st/`.

4. **Validate base directories:**
   - require `$DEV_ROOT/projects/<group>/` and the active-project file from step 8 to exist; do not create them

5. **Create directories safely:**
   - create the code root, its `_tasks` task root, and required `1st` workspace when missing
   - if any target exists as a non-directory, stop and report it
   - leave existing directories in place; do not overwrite or delete anything
   - do not create task folders, draft folders, `task.md`, or `steps.md`

6. **Initialize Git:**
   - inspect `<code-root>/_tasks/` and `<code-root>/1st/` after they exist
   - for each directory, report Git as already initialized when it has a `.git` file or directory
   - otherwise initialize that directory independently:
     ```bash
     git -C <code-root>/_tasks init
     git -C <code-root>/1st init
     ```
   - if either Git initialization fails, report the error and leave created directories in place

7. **Create and register the project layout:**
   - use the shared template at `~/.dots/no_stow/bin/tmux/layouts/default.yml`
   - create `$STOW_DIR/.private/tmuxinator/<project>.yml` by copying that template
   - change only its `name` to `<project>`
   - add or verify this entry under `projects` in `$STOW_DIR/.private/projects.yml` without overwriting an existing entry:
     ```yaml
     <project>:
       checkout_layout: ordinal_workspaces
       code_root: projects/<group>/<name>
       tmux_layout: <project>
       task_provider: local
     ```
   - do not create per-workspace configuration files; all ordinals reuse the project layout

8. **Register the active workspace:**
   - require `$STOW_DIR/refs/dev-env/active-projects.md`
   - verify `<code-root>/1st/` is a Git repo root before registering it
   - compare entries after expanding `$DEV_ROOT`
   - add `$DEV_ROOT/projects/<group>/<name>/1st` under `## Projects` when absent
   - keep project paths sorted and preserve the rest of the file
   - never add inferred sibling workspaces or other projects

9. **Return paths clearly:**
   - show whether the task repository, code root, `1st` workspace repository, project registry entry, and active-project entry were created or already existed
   - show the full task root, first workspace, project registry, and active-project registry paths
   - state that Git initializes on `main` or `master`, which is protected for every non-`env` project
   - before `/workit`, tell the user to create and switch to a task branch manually:
     ```bash
     git -C <code-root>/1st switch -c <task-branch>
     ```
   - remind the user:
     ```text
     cd <code-root>/1st && /draftit ...
     /taskit <project> ...
     /workit <project><number> ...
     ```

## Important Notes

- Do not auto-use this skill without the explicit `/projectit` command.
- Create only project-level roots, the `1st` workspace, the project-level tmuxinator layout, and the registry entries.
- Never overwrite, delete, rename, or replace existing files, directories, or registry entries.
- Do not create parent/base directories, per-workspace tmuxinator files, Ghostty shortcuts, or shell aliases.
- This skill creates ordinal-workspace projects. Register existing standalone repositories manually as `checkout_layout: direct` in `projects.yml`.
