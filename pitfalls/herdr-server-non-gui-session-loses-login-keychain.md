# Claude Code says `Not logged in · run /login` only inside Herdr panes (macOS)

**Symptoms** (grep this section):
- Every `claude` in a Herdr pane shows `Not logged in · run /login`, while
  `claude` in another terminal (or a herdr-core pane) on the same Mac is fine
- `HOME`, `CLAUDE_CONFIG_DIR` and `~/.claude` are identical in both places
- Inside the affected pane:

  ```console
  $ security list-keychains
      "/Library/Keychains/System.keychain"
  $ security show-keychain-info ~/Library/Keychains/login.keychain-db
  security: SecKeychainCopySettings ...: User interaction is not allowed.
  ```

- `claude --resume <id>` later fails with `No conversation found with session ID`
  for sessions opened during this window (they only ran local slash commands,
  so no transcript was ever written)
- The `herdr server` process has PPID 1 and a bare `PATH=/usr/bin:/bin:/usr/sbin:/sbin`;
  `~/.config/herdr/herdr-server.log` shows a recent
  `server shutdown initiated reason=server.stop request from pid N (herdr), parent pid M (bash)`

**First seen**: 2026-11-26 (herdr 0.9.3 → 0.9.5 upgrade, macOS, Claude Code native 2.1.332)
**Affects**: macOS; anything that restarts the Herdr server from a non-GUI
session — SSH, a launchd/background job, an agent or script shell
**Status**: macOS behaviour. `dot_config/shell/24_herdr_keychain.sh` now warns on
shell start in any Herdr/herdr-core pane that cannot see the login keychain

## Root cause

macOS assigns a security (audit) session when a process starts, and children
inherit it. Claude Code stores its OAuth credentials in the login keychain item
`Claude Code-credentials` (no `~/.claude/.credentials.json` on macOS). A server
spawned from a non-GUI session cannot see the login keychain, and every pane it
owns inherits that, so the credentials look absent. A running server never loses
access later; only a restart from the wrong context causes it.

`/login` inside such a pane is not a durable fix, because it cannot write to the
keychain either.

## Fix

From a GUI terminal (Herdr.app, Ghostty, a herdr-core pane):

```bash
herdr server stop
herdr            # or open Herdr.app
```

Verify in any Herdr pane: `herdr-keychain-check` (or `security list-keychains`
lists `login.keychain-db`). Running Claude sessions come back via session
restore / `claude --resume`.

## Prevention

- Do not restart or upgrade the Herdr server over SSH or from background jobs on
  macOS; see also [`herdr-update-handoff-refuses-inside-pane`](herdr-update-handoff-refuses-inside-pane.md).
- The shell-start warning is opt-out with `HERDR_KEYCHAIN_CHECK=0`.
