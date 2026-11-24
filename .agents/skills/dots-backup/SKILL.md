---
name: dots-backup
description: Report backup coverage and status, and run configured backups, checks, and pulls.
---

# Dots Backup

On invocation, run `ruby .agents/skills/dots-backup/scripts/dots_backup.rb` from the dots repo with `STOW_DIR` set. The private job config is `config/inventory.yml`; `config/inventory.example.yml` is the public template. `config/sync-excludes.txt` keeps `.DS_Store` out of all managed rsync and rclone jobs.

1. Use the stored command (`--run NAME --type TYPE`) in an idle sibling tmux pane. Preview first when configured. Report the direction, planned copies, and deletions. A numbered choice explicitly labeled as the real run approves it; no extra `go` or repeated confirmation.
2. Run the requested operation as configured. For the `music` job, use the full `rclone sync` configured in the private inventory. Its source is authoritative and stays unchanged; deletions apply only to the destination. Don't substitute `copy`, delete files by hand, or propose another backup as a routine step. If a required safeguard blocks the exact run, state the blocker before changing anything. Don't offer a real run after a failed or unfinished preview.
3. Follow the current run's log and status in `state/runs/`. Report the result without waiting to be asked. For long runs, give the pane and latest progress; for failures, explain the fix. Distinguish previews and checks from actual backups in status reports.
4. After each step, ask **“What should I do next?”** Give relevant numbered choices, mark the recommendation, and accept a number alone. Scope “stop” to the current job unless there is no other work. Don't make the user re-invoke the skill, repeat context, or run Ruby commands.
