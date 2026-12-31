# Local task branch configuration

Workit must read this file completely before creating, verifying or recording a
local Task branch. Use the resolved Task folder, selected checkout and optional
exact `base_ref` supplied by Workit.

## Config file

Store branch metadata at:

```text
<task-folder>/config.json
```

Use this exact section:

```json
{
  "branch": {
    "name": "<task-branch>",
    "original_base_ref": "<base-ref>",
    "original_base_commit_sha": "<full-base-SHA>",
    "active_base_ref": "<base-ref>",
    "active_base_commit_sha": "<full-base-SHA>"
  }
}
```

Preserve unrelated top-level sections. Require every branch value to be a
non-empty string. Reject conflicting existing branch config instead of
overwriting it.

Original base fields record branch creation and never change. Initialize active
fields to the same values. Only a later explicit successful rebase may update
active fields.

## Local Task setup

Taskit creates or converts the Task folder but does not record local Git
metadata. Workit owns local branch setup immediately before planning.

When the checkout is on a protected `main` or `master`, derive the Task branch
name from the Task folder basename. The explicit Workit invocation authorizes
creating and switching to this one deterministic new branch:

1. Require a clean worktree and require the Task branch not to exist.
2. Fetch `origin`.
3. Use the exact supplied `base_ref` when present. Otherwise require the current
   protected branch to have an upstream and use that exact upstream ref.
4. Resolve the base ref to its full SHA. Without an explicit `base_ref`, require
   the current protected `HEAD` to be an ancestor of that fetched base.
5. Create the Task branch without parent tracking:

   ```bash
   git -C <checkout> checkout --no-track -b <task-folder-basename> <base-ref>
   ```

6. Record the Task branch name, exact base ref, and full base SHA in both the
   original and active config fields.

If the Task branch already exists but is not checked out, stop and ask before
switching. Never reset or overwrite it.

For an exempt project or an already checked-out non-protected branch, use the
current branch as-is. Record the current branch as `name` and the current full
`HEAD` SHA as every original/active base ref and SHA unless complete config
already preserves the branch's known creation base.

If branch config already exists, validate the configured branch and do not
rewrite original values. Preserve unrelated config sections. Never rebase a local Task during setup.

## Reporting

After creating or repairing branch config, report the selected checkout, branch
name, base ref, full base SHA, and config path. Branch setup never pushes.
