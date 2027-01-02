---
name: disk-cleanup
description: >-
  Investigate macOS disk usage, recurring space loss, caches, APFS snapshots,
  and development artifacts. Automatically clear local Time Machine snapshots;
  remove other data only after approval. Command-only
  skill. In Pi, invoke via /skill:disk-cleanup; /disk-cleanup is also accepted
  where that alias is exposed.
allowed-tools:
  - "bash(~/.ai/skills-shared/disk-cleanup/scripts/clean-caches)"
disable-model-invocation: true
---

# Disk Cleanup

This is a command-only skill. Invoking it authorizes deletion of all local
Time Machine snapshots within scope, without a separate confirmation. This
removes those local recovery points. Other cleanup requires the user's choice
after the read-only inspection report.

## Invocation

```text
/skill:disk-cleanup          # Sys only
/skill:disk-cleanup --all    # Sys plus dev, other, and vault
```

Where the alias is available, use `/disk-cleanup` or `/disk-cleanup --all`.

The only supported option is `--all`. With no arguments, inspect Sys only.
With `--all`, also include the `dev`, `other`, and `vault` volumes; do not expand
this to unrelated external disks or cloud-backed content. For other arguments,
show these two forms and stop. The option selects scope; it does not authorize
other file deletion beyond the automatic local Time Machine snapshot cleanup.
Do not pass it to the fixed-list cache cleanup script.

## Workflow

Default to the **Sys container only**, including its Data volume and local
home-directory/application cleanup areas. Inspect disk usage first and present
the report. Always clear all local Time Machine snapshots within scope, without
another approval pause, then let the user choose any other cleanup. Do not
inspect or clean `dev`, `other`, or `vault` unless this invocation includes
`--all`. Other containers remain outside scope. A previous broader scan does
not change the default for a new invocation. Do not remove other files or run
the cache cleanup script before receiving the user's cleanup choice.

The agent performs inspection and approved follow-ups. The bundled script is
only the standard fixed-list cleanup executor, not the full skill workflow.

## Standard cleanup scope

Keep this existing cleanup option available after inspection. The script removes
only these paths:

- `~/Library/Application Support/Insta360/Insta360 Studio/previewer_cache`
- `~/Library/Application Support/Insta360/Insta360 Studio/log`
- `~/Library/Application Support/com.apple.wallpaper/aerials`
- `~/Library/Application Support/Claude/vm_bundles`
- `~/Library/Application Support/Claude/Cache`
- `~/Library/Caches/Homebrew/downloads`
- `~/Library/Caches/Google`
- `~/Library/Caches/BraveSoftware`
- `~/Library/Caches/com.brave.Browser`
- `~/Library/Caches/camoufox`
- `~/Library/Caches/Vivaldi`
- `~/Library/Caches/typescript`
- `~/Library/Caches/com.tinyspeck.slackmacgap.ShipIt`
- `~/.cache/solargraph`
- `~/.npm/_cacache`
- `~/.yarn/berry/cache`
- `~/.cache/uv`
- `~/Library/Logs/browser-monitor` (old diagnostic logs and stack samples; no backup)

After removing those paths, the script runs
`HOMEBREW_NO_AUTO_UPDATE=1 brew cleanup -s` when Homebrew is installed.
Include both the fixed paths and Homebrew cleanup in the report's standard
cleanup option.

At the end, it prints what was removed, approximate disk space freed, and manual follow-ups:

- Codex runtime cache skipped while Codex may be running: `~/.cache/codex-runtimes`
- Telegram local media/cache should be cleaned from Telegram settings.
- Old asdf runtimes should be reviewed with `asdf list` and removed with `asdf uninstall <plugin> <version>`.

It intentionally does **not** remove Android emulators/SDKs, browser profiles, Slack data, Telegram data, Codex runtime cache, asdf runtimes, or whole app support folders.

## Cleanup exclusions

- `~/Library/Caches/ms-playwright` and `~/Library/Caches/Cypress`: preserve
  installed test-browser binaries. These are tools, not ordinary disposable
  caches. Removing them breaks tests until they are reinstalled; do not include
  either directory in standard cleanup.

- `~/.config/xnviewmp/Thumb.db`: preserve this file. Do not propose it as a
  cleanup candidate or delete it, including during additional cleanup.

## Phase 1: Read-only inspection and report

Use Sys-only scope unless this invocation includes `--all`; then also inspect
`dev`, `other`, and `vault`. Honor any narrower restriction. Storage metadata may identify other
containers, but do not scan their contents or include them as cleanup candidates
by default. Apply the same scope to resolved cleanup paths, including home and
Homebrew paths. For volumes in scope, resolve the actual mount points and APFS
container membership using read-only storage metadata, such as
`diskutil apfs list` and `diskutil info`. Do not assume a volume name is its mount
point or that `$HOME` shares their container. Record the container's free space once, not the sum of
per-volume available-space figures. Report any other containers separately.
If a target volume is absent, locked, or unmounted, report that limitation;
do not mount or unlock it as part of inspection.

Inspect first-level usage on the available volumes in scope, then drill into the
largest local folders. Avoid traversing the same paths twice when inspection
roots overlap. Do not follow symlinks, cross into unrelated mounted storage,
or scan cloud-backed content. Report permission-limited and skipped areas
without claiming full coverage. List discovered paths before issuing follow-up
commands on those literal paths.

For development projects, look for large caches, dependency folders, and
generated/build output. Report these as candidates, not automatically disposable
files: ignored or untracked status does not prove data is safe to delete.
Distinguish source code and local changes from rebuildable data, databases,
diagnostics, runtimes, backups, and other user data. Explain deletion consequences
and any rebuilding or downloading needed. Respect standing backup requirements
for state version control cannot restore.

### Account for the space before proposing cleanup

When free space has fallen again, investigate the increase before repeating a
cache purge. Start with volume accounting, swap, and snapshots before recursive
scans or administrator checks. A successful cache cleanup does not prove the
recurring cause was fixed.

1. Resolve the current Data volume and its container with
   `diskutil info /System/Volumes/Data` and `diskutil apfs list`. Record a
   timestamp, container capacity/free bytes, and usage for Data, System,
   Preboot, Recovery, and VM. Device identifiers can change after a restart.
   Compare with the last verified measurements when available. Do not add the
   same container's available space across its volumes.
2. Read `sysctl vm.swapusage`. Distinguish live swap usage from persistent Data
   growth and from the VM volume's allocation. A restart can reclaim swap, but
   does not delete caches, histories, databases, or snapshot-retained blocks.
   Never delete swap files, sleep images, or system VM directories manually.
3. Inspect Data-volume snapshots using `diskutil apfs listSnapshots` on the
   resolved identifier, and inspect `tmutil status`. Record exact names and
   purgeable status. A snapshot may retain deleted blocks, but its presence
   does not prove the unexplained bytes belong to it. Do not infer snapshot
   savings by subtracting an incomplete `du` scan from volume usage. If private
   or exclusive size is unavailable, report savings as unknown. List local
   Time Machine snapshots as automatic cleanup, not an approval choice. Never
   treat macOS update snapshots or arbitrary APFS snapshots as cleanup targets.
   Keep snapshot cleanup separate from the fixed-list cache script.
4. Measure non-overlapping local roots read-only. Include home, applications,
   Homebrew, `/Library`, `/private/var`, and the writable system data under
   `/System/Volumes/Data/System`. Do not count firmlink aliases twice.
   `du` totals can count shared APFS clone extents more than once; do not present
   their sum as physically reclaimable space. Keep cloud-backed content out of
   the scan and name that accounting limitation.
5. Record inaccessible roots and command errors. If a material gap remains,
   request a narrow administrator-level read-only size check of the blocked
   roots, such as `.fseventsd`, `.Spotlight-V100`, `.DocumentRevisions-V100`, and
   protected parts of `/private/var`. Do not change permissions, disable SIP,
   or assume the gap is disposable data. Do not retry a password-required sudo
   command repeatedly or request the user's password in chat.
6. Check deleted-but-open files with `lsof -nP +L1` when accounting still does
   not add up. Summarize rather than dumping the full process listing. Count
   shared file entries once by device and inode; many processes can map the
   same deleted file. Separate files on other volumes and distinguish logical
   size from physical allocation. Do not stop their owners automatically.
7. If space is falling during inspection, compare timestamped volume and
   directory measurements to find the growing area. Inspect process memory
   and background build/test jobs when swap or memory pressure is material;
   inactivity alone does not establish that a process is unused. Report what
   is proven, what remains unexplained, and the exact access or user decision
   needed to finish. Do not promise a lasting free-space target from a cache
   estimate or a restart alone.

### Time Machine retention is not a cache leak

[Apple documents the retention policy](https://support.apple.com/en-us/102154):
ordinary local snapshots are kept for about 24 hours, but an additional snapshot
of the last successful backup is kept until space is needed. A restart is not a
purge trigger. Deleting a file can therefore remove its directory entry without
releasing the blocks retained by a snapshot.

macOS counts snapshot space as available storage. Distinguish this reclaimable
space from the raw unallocated container bytes reported by `diskutil`. A fall
below 50 GB of unallocated space alone does not prove a storage failure, and
macOS does not promise to maintain that particular threshold. Do not equate
snapshot size with reclaimable bytes when shared extents have not been measured.

If recurrence needs explaining, inspect the backup schedule read-only without
printing the full preference file or destination details. Automatic backups can
recreate local snapshots. Apple's documented Manual backup-frequency option
stops automatic backups too; it is not an independent local-snapshot switch.
Keep the backup schedule unchanged. Clear local Time Machine snapshots during
this explicitly invoked skill, not through a background job or recurring purge.
Avoid unrelated assurances about backup media when explaining a Sys-only space
problem.

On Squirrel, 2027-01-01, automatic backups were enabled with a 604800-second
(weekly) interval. Removing the purgeable local snapshot
`com.apple.TimeMachine.2026-12-31-134900.local` reclaimed 18.80 GB: raw free space
rose from 36.73 GB to 55.52 GB, Data usage fell to 119.09 GB, and no Data snapshots
remained. Swap was zero; the weekly backup settings were left unchanged. This
confirms another snapshot-retention incident, not a new explanation based on
swap or cache-directory totals.

### Verified recurrence: Squirrel, 2026-12-15

After a restart, swap usage was zero, but Sys had only 18.51 GB free and the Data
volume accounted for 156.05 GB. The user approved removal of the single purgeable
local Time Machine snapshot `com.apple.TimeMachine.2026-12-11-212429.local`.
After deletion, Data usage was 121.74 GB and container free space was 52.82 GB:
**34.31 GB was reclaimed from snapshot-retained blocks**, without another restart
or a cache purge. These are decimal GB and a historical measurement, not a
promised saving for future snapshots. The individual retained files were not
identified.

After the affected apps were closed, the separately approved cache cleanup
reclaimed another 7.93 GB. Final container free space was 60.74 GB, Data usage
was 113.81 GB, no Data snapshots remained, and swap usage was zero. Playwright,
Cypress, browser profiles, installed runtimes, and databases were preserved.

The snapshot deletion command exceeded its tool timeout, but a fresh snapshot
listing showed it was gone and storage metadata confirmed the reclaimed space.
After a timeout, verify the operation's state before retrying it. Do not confuse
an invocation timeout with a failed underlying operation.

This incident explains why deleting files or restarting can leave substantial
space occupied. Local snapshots preserve old file blocks across restarts; their
actual release must be verified. Do not disable Time Machine to prevent
recurrence. Snapshot removal previously required separate approval; the current
policy authorizes all in-scope local Time Machine snapshots on each invocation.

### Other cleanup areas

Measure existing paths in the standard cleanup list above, then check these
existing areas read-only and report candidates with their sizes. Do not run
cleanup, install tools, update packages, or create caches merely to inspect them.

1. Inspect first-level disk usage under `$HOME`, `~/Library`, `/Applications`,
   and `/opt/homebrew`. Drill into the largest local folders and look for files
   over 500 MiB. Do not follow symlinks, cross into unrelated mounts, or scan
   cloud-backed storage.
   Report permission-limited areas rather than claiming full coverage.
2. Check overlooked caches: `~/Library/Caches/Yarn`, `~/.npm/_npx`,
   `~/Library/Caches/node-gyp`, `~/Library/Caches/pnpm`, and
   `~/.cache/selenium`. Also inspect
   `~/Library/Caches/Ladybird`, `~/Library/Caches/com.vivaldi.Vivaldi`, and
   `~/Library/Application Support/Google/GoogleUpdater/crx_cache`. Keep these
   additional candidates separate from the fixed standard list. Do not broaden
   an updater-cache target to a browser profile or whole app-support directory.
   Explain that rebuilding or downloading may be needed; Selenium's cache
   contains actual drivers. Require affected tools/apps and updaters to be
   closed before any approved cleanup.
3. Browser-monitor diagnostics are included in the standard cleanup option
   above by user request, but have not been deleted during inspection. Do not
   archive them or retain recovery copies. Do not print private log contents.
   Wait for any active browser spike investigation to finish before cleanup.
4. Check retained versions under `~/.codex/packages/app-server-daemon/releases`
   and `~/.local/share/claude/versions`. Compare with each installation's current
   symlink and check running processes before proposing removal. Never assume
   that every non-current version is unused. Report `~/.cache/codex-runtimes`
   separately; do not delete runtimes that may be in use.
5. List installed asdf versions and sizes within scope. Inspect project runtime
   declarations only when their projects directory is in the explicitly approved
   scope. In the default Sys-only workflow, do not scan `$DEV_ROOT/projects` on
   another container. Report that dependency verification is incomplete and do
   not call a runtime unused without that evidence. Include hidden and ignored
   version files, while excluding dependency,
   generated, Git, and test-fixture directories. Check `.tool-versions`,
   `.ruby-version`, `.node-version`, `.nvmrc`, `.python-version`, Mise configs,
   Gemfile Ruby declarations, package.json engines, and pyproject.toml Python
   requirements. Read only relevant declarations, not surrounding secrets.
   Also check home/ancestor defaults and global tools installed in candidate
   runtimes. Report conflicting declarations. Distinguish "no declaration found"
   from "unused"; preserve the runtime running this agent. Use
   `asdf uninstall <plugin> <version>` only after approval of exact versions.
6. Check `~/.android/avd`, `~/Library/Android/sdk`, and Android Studio separately.
   Explain that deleting an emulator loses its apps/local data but leaves Studio
   and the SDK usable; another emulator or a physical device is then needed.
   Require separate approval for emulator, SDK, or application removal.
7. Report old recovery copies such as `~/.pi-backups`, `~/.pi/agent_bkp`, and
   `~/.dots-public-history-rewrite-backup-*`. Do not treat age or a backup-like
   name as permission to delete. Ask before creating or retaining recovery
   copies on another disk; follow standing state-change safety rules.
8. Check Homebrew's Cellar for multiple installed formula versions and report
   large applications the user might no longer use. Treat PostgreSQL directories
   under `/opt/homebrew/var` as database content, not package leftovers; keep
   them unless the user explicitly approves removal of the specific data.

Present one report before any deletion. Identify each candidate's path, size,
volume, consequences, and whether it is automatic local Time Machine snapshot
cleanup, standard cache cleanup, or an additional approval choice. Summarize
rebuildable caches separately from
diagnostics, app/runtime versions, backups, and user/database data. Show shared
container free space once and clearly identify inspection limitations.

## Phase 2: Approved cleanup and verification

### Automatic local Time Machine snapshot cleanup

After the read-only report, clear all local Time Machine snapshots on each
in-scope volume. Do not request another confirmation or present keeping these
snapshots as a cleanup choice. Invoking this skill is the authorization.

1. Resolve the in-scope mount points and list their snapshots. Only target local
   Time Machine snapshots named `com.apple.TimeMachine.*`; preserve macOS update
   snapshots and all other APFS snapshots. Do not create replacement backups.
2. Check `tmutil status`. If a backup is running, wait until it finishes; do not
   stop it or change its schedule.
3. Use the volume-specific form, once for each in-scope volume containing local
   Time Machine snapshots. For the default Sys Data volume:

   ```bash
   tmutil deletelocalsnapshots /System/Volumes/Data
   ```

   With `--all`, also use the resolved mount points of `dev`, `other`, and
   `vault` when they contain local Time Machine snapshots. Do not use the date
   form, which can affect matching snapshots on other mounted volumes.
4. Verify the local Time Machine snapshots are gone and measure the actual
   container free-space change. After a timeout, check state before retrying.
   If OS authentication is required, report that blocker rather than bypassing
   it. Report failures or remaining snapshots; do not claim they were cleared.

### Other approved cleanup

Offer the existing standard cache cleanup and the specific additional
candidates. Wait for the user's choice; require approval of exact paths or
versions for additional removals. Check affected tools/processes and require
them to be stopped when necessary. Do not stop processes automatically.

Only if the user chooses standard cleanup and all existing executor targets
resolve within the approved scope, run:

```bash
~/.ai/skills-shared/disk-cleanup/scripts/clean-caches
```

Retain the script's `CLOSED` confirmation that affected apps are closed and
browser spike investigations have finished. It warns that browser diagnostics
will be deleted without a backup. Do not bypass or supply that confirmation on
the user's behalf. The script may clear home-directory caches on a different
container; make that distinction clear in the report.

Perform only approved additional removals, respecting the safety rules above.
After cleanup, verify the approved targets are gone and required apps/runtimes
remain. Re-read storage metadata and report the shared APFS container's free
space once. Keep other containers' figures separate; do not use the script's
measured free-space delta as the shared container's reclaimed space unless
you verified they belong to the same container. Separate removed targets from
skipped or failed removals in the final report. Compare the actual container
change with the estimate, accounting for snapshots, shared extents, and concurrent
activity. Report any remaining unexplained usage honestly. Do not declare the
recurring space problem solved merely because the chosen cache paths are gone.
