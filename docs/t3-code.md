# T3 Code on Squirrel and Oma

Use T3 Code on the Mac or Android to work with Pi on either host. **Choose the host that owns the checkout.** T3 Connect gives both clients access to the same hosts. It does not copy repositories, tasks, Pi accounts or sessions between them.

| | Squirrel | Oma |
|---|---|---|
| Host | macOS desktop app | Headless Linux user service |
| Pi profile | Explicit profile directory | Default profile |
| Availability | Keep the Mac awake and the desktop app open | Independent of the Mac; starts after disk unlock and boot |

Android is a client only. When the Mac is offline, Android can still work on projects hosted on Oma. T3 Connect and Pi authenticate separately.

## Configure a host

### Squirrel

Install [T3 Code Desktop](https://t3.codes/docs/install). Under **Settings → Sharing & access**, sign in and enable **T3 Connect**. Sign in to the same account on Android. Squirrel deliberately has no background service.

### Oma

Run these commands **on Oma** for a fresh installation, as the normal user. The official installer provides a standalone CLI; no desktop app, npm package or custom service is needed.

```sh
curl -fsSL https://t3.codes/install.sh | sh
loginctl enable-linger "$USER"
t3 up --connect --no-lan --headless
```

Complete the sign-in on a trusted device using the existing T3 Connect account. `t3 up` installs the user service. Lingering keeps it running after logout. LAN access stays off. SSH over [Tailscale](tailscale.md) is for administration, not a requirement for T3 Connect.

Check **Settings → Environments** on both clients. Both hosts should appear.

## Pi settings

In **Settings → Providers**, select the target environment first. Enable **Pi** only. Leave standalone Codex and Claude Code disabled. Select Codex models *inside Pi* so the shared skills, rules and permission extension load.

| Pi instance setting | Squirrel | Oma |
|---|---|---|
| Binary | `$HOME/.local/bin/pi` | `pi` on PATH |
| `PI_CODING_AGENT_DIR` | Absolute path to the selected Pi profile | Leave unset (`~/.pi/agent`) |
| `MACHINE_NAME` | `squirrel` | `oma` |
| `DEV_ROOT` | Absolute path from `.private/shell.zsh` | `$HOME/dev` |
| `STOW_DIR` | `$HOME/.dots` | `$HOME/.omadots` |

`$HOME` is shorthand here. Enter absolute paths for the target host in T3.

Add variables in the saved Pi instance's **Environment** section, not **Launch arguments**. The background service does not inherit all of Oma's interactive shell settings. Do not copy Squirrel's environment wholesale. Authenticate Pi locally in the selected profile on each host.

- **Models:** `Pi default` lets Pi choose. Select a named model to see exactly which one you requested.
- **Permissions:** T3 **Full access** leaves approval decisions to Pi. Verify `/permissions` shows **Repository** in a registered checkout. If the extension is missing, use T3 **Supervised** until it is restored. Neither mode is an OS sandbox.

## Projects and threads

1. Select the environment. Open the existing checkout, not the parent containing `_tasks`. Keep the registered workspace layout rather than creating a new worktree by default.
2. To continue terminal Pi sessions, use **Settings → Projects → Import projects and their threads** on that host. Select the checkout even if it is already in T3. Look under **Settled** and open the imported thread. Rename projects called `1st` or `3rd` for clarity.
3. Import is not live two-way sync with terminal Pi. T3 resumes the native session file, but the displayed history can be shorter. Avoid using the same session concurrently from a terminal. See [import limits](https://github.com/pingdotgg/t3code/blob/main/docs/user/welcome-page.md#import-limits).

## Ownership and maintenance

- Edit this reference on Squirrel at `~/.dots/docs/t3-code.md`. Oma pulls it automatically after publication. Do not edit Oma's `~/.dots` clone. Oma-specific wiring belongs in `~/.omadots`; see `~/.omadots/docs/setup.md` on Oma.
- Keep `~/.t3/userdata/` local to each host, including `settings.json`, authentication state and the thread database. Do not Stow or sync it. Never commit tokens or pairing links.
- On Oma, T3 manages `~/.local/bin/t3`, `~/.t3/runtime/` and `~/.config/systemd/user/t3code.service`. Do not duplicate the generated unit in `.omadots`. Update with `t3 update` when no turns are running. Update the Mac through the desktop app.

### Troubleshooting

- **Oma unavailable:** Run the checks below on Oma. Expect `Linger=yes`, an enabled and active service, T3 Connect on, LAN off and no failed user units. Check the service log at `~/.t3/userdata/logs/boot-service.log` if needed.
- **Missing skills:** Check the host, Pi provider and profile first. Try `/skill:draftit help`. After changing skills or extensions, use **Restart agent session** in the desktop command palette for the affected thread.
- **Wrong project or tasks:** Check the working directory and the three machine variables above against the host's `$STOW_DIR/.private/projects.yml`. Confirm the sibling `_tasks` repository is readable.

```sh
loginctl show-user "$USER" -p Linger
systemctl --user is-enabled t3code.service
systemctl --user is-active t3code.service
t3 status
systemctl --user --failed --no-legend
```

Upstream: [Pi](https://t3.codes/docs/providers-pi) · [Remote access](https://t3.codes/docs/remote-access) · [Background service](https://t3.codes/docs/background-service)
