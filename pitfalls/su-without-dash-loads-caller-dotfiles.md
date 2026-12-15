# `su <user>` prints `compinit:527: permission denied: /Users/<caller>/.cache/...` and loads the caller's dotfiles

**Symptoms** (grep this section): `compinit:527: permission denied: /Users/<caller>/.cache/agent-warmup/completions/_agent-warmup`, `override rw-------  <caller>/staff for /Users/<caller>/.cache/agent-warmup/completions/_agent-warmup? (y/n [n])`, `mv: rename /tmp/agent-warmup-completion.XXXXXX to /Users/<caller>/.cache/agent-warmup/completions/_agent-warmup: Permission denied`; right after `su <other-user>` (no `-`) on a box where both users run these dotfiles.

**First seen**: 2026-12-15 on a Mac mini shared by two admin users.
**Affects**: any host where `su <user>` / `sudo -u <user> zsh` is run from a shell that already sourced these dotfiles.
**Status**: fixed — guard at the top of `dot_zshenv.tmpl`.

## Root cause

`su` without `-`/`-l` keeps the caller's exported environment and only resets
`HOME`/`SHELL`/`USER`. The shared layer exports `XDG_*_HOME`, `ZSH`,
`ZSH_CONFIG_DIR` and `FPATH`, and every file reads them as
`${XDG_CACHE_HOME:-$HOME/.cache}` — so the inherited values WIN over the new
`$HOME`. The target user's shell then loads the caller's oh-my-zsh and config
dir, runs compinit over the caller's completion dirs (`permission denied`:
the caller's home is `drwxr-x---`), and `52_agent_warmup.sh` tries to write
its completion into the caller's cache. Inherited `PATH` also makes tools
resolve to the caller's copies (`which claude` → `/Users/<caller>/.local/bin/claude`,
which made an ansible "is Claude Code installed?" check give a false positive).

## Fix (shipped)

`dot_zshenv.tmpl` (sourced first, by every zsh) unsets `XDG_{CONFIG,CACHE,DATA,STATE}_HOME`,
`ZSH`, `ZSH_CACHE_DIR`, `ZSH_CONFIG_DIR`, `BASH_CONFIG_DIR` and filters `fpath`/`path`
entries when they point under `/Users/*` or `/home/*` but NOT under the
current `$HOME`. Values inside your own home, or outside any home, are kept.

## Things that do NOT fix it

- Answering `y` to the `override rw-------` prompt — the caller's home is not
  writable by the target user; `mv` still fails.
- Relying on `${VAR:-default}` defaults — the inherited value is non-empty.

## Workaround without the fix

Use a login switch: `su - <user>` or `sudo -iu <user>` (clean environment).
Bash has the same exposure (`dot_bashrc.tmpl` is not guarded).
