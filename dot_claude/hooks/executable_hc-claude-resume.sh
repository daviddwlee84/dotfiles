#!/bin/sh
# Claude Code SessionStart hook: tell herdr-core (hc) how to resume this Claude
# session, so a kept hc terminal (Herdr App) restarts `claude --resume <id>` in
# its folder after a reboot, a crash or a core stop instead of a bare shell.
#
# hc (>= 0.1.23) learns a program's resume command only from an authenticated
# OSC 7577 report the program writes to its terminal; Claude Code does not send
# one itself, and herdr's own Claude integration (herdr-agent-state.sh) talks to
# the herdr TUI socket only. Wire format, from herdr-core
# crates/herdr-core/tests/resume.rs + src/resume/protocol.rs:
#   ESC ] 7577 ; pid=<owner>:time=<unix>:argv=<b64>,<b64>...:cwd=<b64>:mac=<hex> ESC \
#   mac = sha256("<body>:$OSC7577_TOKEN"), time within +-60 s of hc's clock.
# <owner> must be the long-lived Claude process (a descendant of the terminal's
# shell): hc drops the record when the owner exits normally, so quitting Claude
# on purpose still leaves a plain shell.
#
# Also labels the terminal claude.session=<id> (best effort) so the mapping is
# visible in `hc get` / terminals.json for manual recovery.
# No-op outside hc (no OSC7577_TOKEN), for subagents, and on any error.

[ -n "${OSC7577_TOKEN:-}" ] || exit 0
input=$(cat 2>/dev/null) || exit 0
case $input in *'"agent_id"'*) exit 0 ;; esac
sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([0-9A-Za-z-]*\)".*/\1/p')
[ -n "$sid" ] || exit 0

# Walk up from this hook to the Claude process (native `claude ...` or
# `node .../claude ...`); the hook's own sh/bash wrappers exit at once.
owner=
pid=$$
i=0
while [ "$i" -lt 16 ]; do
  pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
  case $pid in '' | 0 | 1) break ;; esac
  case " $(ps -o args= -p "$pid" 2>/dev/null)" in
    ' claude' | ' claude '* | */claude | */claude' '*) owner=$pid; break ;;
  esac
  i=$((i + 1))
done
[ -n "$owner" ] || exit 0

# Claude runs hooks without a controlling terminal, so /dev/tty fails (ENXIO).
# Write to the Claude process's own terminal device instead (macOS: ttys012,
# Linux: pts/3). See herdr-core#510.
tty=$(ps -o tty= -p "$owner" 2>/dev/null | tr -d ' ')
case $tty in '' | '?' | '??' | -) exit 0 ;; esac
dev=/dev/$tty
[ -w "$dev" ] || exit 0

b64() { printf '%s' "$1" | base64 | tr -d '\r\n'; }
sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi
}

body="pid=$owner:time=$(date +%s):argv=$(b64 claude),$(b64 --resume),$(b64 "$sid"):cwd=$(b64 "$(pwd -P)")"
mac=$(printf '%s:%s' "$body" "$OSC7577_TOKEN" | sha256) || exit 0
# shellcheck disable=SC1003 # the trailing \\ is the ST terminator (ESC \)
printf '\033]7577;%s:mac=%s\033\\' "$body" "${mac%% *}" >"$dev" 2>/dev/null || exit 0

if [ -n "${HC_TERMINAL_ID:-}" ]; then
  hc=$(command -v hc 2>/dev/null || command -v herdr-core 2>/dev/null)
  [ -n "$hc" ] || [ ! -x "$HOME/.local/bin/hc" ] || hc=$HOME/.local/bin/hc
  [ -n "$hc" ] && "$hc" label "$HC_TERMINAL_ID" "claude.session=$sid" >/dev/null 2>&1
fi
exit 0
