---
name: cleanit
description: >-
  Clean up this session's resources unless it has pending post-merge actions.
  Command-only skill. In Pi, invoke via /skill:cleanit; /cleanit is also
  accepted where that alias is exposed.
disable-model-invocation: true
---

# Cleanit

## Invocation

Use `/skill:cleanit` in Pi. Wait for the explicit slash command. Do not run this skill from a general cleanup request.

## Check before any cleanup

This check takes precedence over normal cleanup. Never create or delete `post-merge.json`. Only remove verified completed actions as described below.

Use [task resolution](../components/task-resolution.md) to identify the session's registered project. Before treating a linked worktree as unregistered, resolve its checkout root with `ProjectState.registered_checkout` from `$STOW_DIR/no_stow/bin/tmux/project-state.rb`. Use the returned project root (second value), just as the post-merge writer does. If no registered project applies, proceed directly to normal cleanup.

Check for `post-merge.json` at the registered project root (`checkout_path` for direct projects, `code_root` for ordinal workspaces). If absent, proceed silently to normal cleanup.

Check entries for tasks and PRs this session worked on. A reference to another task or PR does not establish ownership.

1. For each action, check the session's evidence. An explicit user confirmation or a verified result can establish completion. Check every part of a combined action. A merge, closed issue, plan, or general wrap-up alone is not proof. Do not perform outstanding work during cleanup.
2. Automatically clear only completed actions. Use `ProjectState.update` from the helper above to lock the existing file. Inside the lock, require each affected entry to match the one reviewed. Remove only the verified actions from that exact entry and delete its key if no actions remain. Preserve unrelated entries and pending or uncertain actions.
3. Re-read the file and verify the result. If any matching action remains, ownership is ambiguous, or a check or update fails, **skip the entire cleanup**. Preserve session resources, report the unresolved actions or error and file path, and stop.
4. Otherwise proceed to normal cleanup. Include any cleared actions in the cleanup report.

## Normal cleanup

Treat this session's work as finished. Abandon outstanding verification and follow-ups.

Preserve permanent deliverables, pre-existing resources, and resources actively used by other sessions. Verify ownership before removing anything. Default to removing verified session-owned resources. Do not create replacement backups or keep resources for hypothetical recovery, future reference, unfinished QA, or possible follow-up work.

1. Stop all processes started by this session.
2. Remove all worktrees created by this session, including their uncommitted changes.
3. Delete session-created temporary files, scripts, screenshots, logs, reports, backups, caches, build artifacts, and local test databases.
4. Verify the result. Report what was removed, disk space and memory reclaimed, and every remaining session-created resource with a concrete reason for retaining it.
