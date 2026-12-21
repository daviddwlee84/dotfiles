# Orca

Enable `installCodingAgents` and run `chezmoi apply`. GUI bundles and Herdr are independent.
The macOS cask skips existing app bundles. If the CLI is absent, register it in Orca Settings → General.
On Ubuntu Desktop the coding_agents role installs the official deb. Headless Linux, WSL
and no-root Linux use the per-user server in `~/.local/opt` on x64/ARM64 with glibc 2.28+.
An existing `orca-ide` takes precedence. Keep GNOME's `orca` intact.

Check `orca --version` on macOS or `orca-ide --version` on Linux. Installation does
not launch or pair a server. Use [Remote Servers](https://orca.dev/docs/remote-servers)
to pair through a private network or a loopback forward. Keep pairing links and profiles
out of dotfiles. Upgrade separately through the desktop updater or a reviewed server
release. Stop a running server before switching its versioned symlink.
