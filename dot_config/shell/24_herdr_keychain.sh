# 24_herdr_keychain.sh - warn when a Herdr pane cannot see the macOS login keychain.
#
# macOS fixes a process's security session when it starts, and children inherit
# it. A `herdr server` (or herdr-core daemon) started outside the GUI login
# session (from SSH, a launchd/background job, or an agent's non-GUI shell)
# hands every pane a session whose keychain search list is only
# System.keychain. Keychain-backed CLIs then fail silently: Claude Code shows
# "Not logged in · run /login", and `gh`/git credential helpers can break too.
# Fix: restart the server from a GUI terminal (Herdr.app, Ghostty, ...).
# See pitfalls/herdr-server-non-gui-session-loses-login-keychain.md.
#
# Cost: one `security` exec (~8 ms), only in interactive Herdr shells on macOS.
# Opt out: HERDR_KEYCHAIN_CHECK=0.

case "$OSTYPE" in darwin*) ;; *) return 0 ;; esac

# herdr-keychain-check [-q]: exit 0 when login.keychain-db is in the search
# list, 1 otherwise. Without -q it explains the failure on stderr.
herdr-keychain-check() {
    if security list-keychains 2>/dev/null | grep -q 'login\.keychain'; then
        [ "$1" = "-q" ] || echo "herdr-keychain-check: login keychain visible (ok)"
        return 0
    fi
    [ "$1" = "-q" ] || {
        echo "herdr-keychain-check: login keychain NOT visible in this pane." >&2
        echo "  The Herdr server was likely started outside the GUI session (SSH / background job)." >&2
        echo "  Keychain-backed tools (Claude Code, gh, git credentials) will act logged out." >&2
        echo "  Fix: from a GUI terminal run 'herdr server stop', then 'herdr' (or open Herdr.app)." >&2
    }
    return 1
}

case $- in *i*) ;; *) return 0 ;; esac
[ "${HERDR_KEYCHAIN_CHECK:-1}" = "0" ] && return 0
[ -n "${HERDR_ENV:-}${HC_TERMINAL_ID:-}" ] || return 0
command -v security >/dev/null 2>&1 || return 0

herdr-keychain-check -q || herdr-keychain-check
