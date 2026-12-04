# tmux-agent-status

**Know which agent tabs are working—and which need your attention.**

Compact activity and notification indicators for tmux. Keep your theme, keep
working in another session, and come back when a tab has something for you.

[![Tests](https://github.com/benremer/tmux-agent-status/actions/workflows/test.yml/badge.svg)](https://github.com/benremer/tmux-agent-status/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Beta](https://img.shields.io/badge/release-beta-d29922.svg)](https://github.com/benremer/tmux-agent-status/releases)

![A selected shell tab, softly highlighted working agent tabs, an amber notification tab, and indicators for other sessions](docs/images/overview.png)

[Install](#install) · [Set up your agent](#set-up-your-agent) ·
[Choose your layout](#choose-your-layout) · [Options](#options) ·
[Troubleshooting](docs/TROUBLESHOOTING.md)

| Indicator | Meaning |
|---|---|
| ⚙ | An agent is working. The compact preset adds a soft tab accent. |
| <img src="docs/images/bell.png" alt="bell" height="16"> | A window has an unread terminal bell. Visit that window to acknowledge it. |
| Corner ⚙ / <img src="docs/images/bell.png" alt="bell" height="16"> | Work or notifications exist in another session on this tmux server. |
| Broken link (stale) | An SSH tab's [remote tmux](#remote-tmux-over-ssh) stopped reporting. |
| No icon | No work or notification to show. |

The bell is a [Nerd Font](https://www.nerdfonts.com/) glyph, sized like the
cog. If your terminal font is not a Nerd Font and the bell shows as a box, set
`@agent-status-icons 'emoji'` to use 🔔 instead.

A bell takes priority over the running icon on a tab. Both can appear in the
corner. Your selected tab keeps its normal highlight while working.

No daemon, transcript scraping, or model requests. Local activity detection
uses native tmux formats. Remote relay freshness uses a cached clock command
during status refreshes. Optional adapters report Claude turn events or
Antigravity's activity title.

Requires **tmux 3.4+**, on Linux or macOS. This is a beta: options may still
change between releases.

## Install

### With TPM

Add these **before** your existing TPM initialization line, after any theme
plugin entries:

```tmux
set -g @plugin 'benremer/tmux-agent-status'
set -g @agent-status-preset 'compact'
set -g monitor-bell on
set -g bell-action any
set -g visual-bell off
```

Press **prefix + I** to install with [TPM](https://github.com/tmux-plugins/tpm).
Then [set up your agent](#set-up-your-agent). Do not also add a manual
`run-shell` load when using TPM.

### Without TPM

```sh
git clone https://github.com/benremer/tmux-agent-status.git \
  ~/.tmux/plugins/tmux-agent-status
```

Add this near the end of `~/.tmux.conf`, after your theme:

```tmux
set -g @agent-status-preset 'compact'
set -g monitor-bell on
set -g bell-action any
set -g visual-bell off
run-shell '~/.tmux/plugins/tmux-agent-status/agent-status.tmux'
```

Reload with `tmux source-file ~/.tmux.conf`, then set up your agent below.
Existing sessions can stay running.

`visual-bell off` forwards bells without tmux's temporary “Bell in window”
message, which pauses pane drawing until it clears. Tab and corner bell
indicators still work. Use this setting in each layer when nesting tmux.

## Set up your agent

| Agent | Running cog | Completion bell |
|---|---|---|
| Codex | No setup | No setup |
| Claude Code | Install the adapter | Install the adapter; `terminal_bell` recommended |
| Antigravity (`agy`) | Install the title adapter | Included with the title adapter |
| Other agents | A busy title or an adapter | Included with a busy title |
| Agents in a [remote tmux over SSH](#remote-tmux-over-ssh) | One option on the remote | Included |

For agents that show a spinner in their terminal title, the plugin rings the
tab's bell itself when the spinner goes away. That is the
[completion bell](#completion-bell), and it needs no agent configuration.

### Codex

Nothing to set up. Codex's default terminal title includes `activity`, and the
plugin uses its busy spinner for both the running cog and the completion bell.
If you customize Codex's title items, keep `activity`.

For a shell job that continues after the turn, add the following to the
job's launcher. `$$` must be the PID of the script that stays alive for
the entire job. Run it on the host that owns the agent pane.

```sh
tracker="$HOME/.tmux/plugins/tmux-agent-status/scripts/track-job"
if [ -x "$tracker" ]; then "$tracker" "$$" || :; fi
```

The tracker requires Python 3.6+ and the pane's `TMUX` and `TMUX_PANE`
environment variables. Each registered job keeps the pane busy until it
exits. Completion bells still follow the agent's turn.

Codex has its own bell setting, `notification_method = "bel"` under `[tui]`
in `~/.codex/config.toml`. You don't need it with this plugin. If you have it
set, both may ring at the end of a turn; remove that line, or set
`@agent-status-completion-bell off` to keep only Codex's bell.

### Claude Code

Claude needs the included adapter for **both** indicators. Recent Claude
versions keep a static title inside tmux, so the cog has nothing to match
without it. And Claude's default notification channel (`auto`) sends nothing
inside tmux, so without it a finished turn rings no bell either.

**1. Install the adapter.** Link it into Claude's skills directory:

```sh
mkdir -p ~/.claude/skills
ln -s ~/.tmux/plugins/tmux-agent-status/adapters/claude \
  ~/.claude/skills/tmux-agent-status
```

If that destination already exists, inspect it instead of overwriting it.
Restart/resume Claude. It may show its normal plugin trust prompt.

The adapter shows the cog while the main turn runs. It rings the bell when the
main turn finishes. The cog also covers subagents, so it stays on while a
workflow's agents run after the main turn has ended.
Cancellation and subagent completion do not ring. It does
nothing outside an interactive tmux session.

**2. Recommended: set Claude's notification channel to the terminal bell.**
In Claude, run `/config` and set **Notifications** to **Terminal Bell**. Or
add this top-level key to `~/.claude/settings.json`, alongside your other
settings (if the file doesn't exist yet, wrap it in `{ }`):

```json
"preferredNotifChannel": "terminal_bell"
```

This setting decides how the bell reaches tmux:

| `preferredNotifChannel` | Completion bell in tmux |
|---|---|
| `terminal_bell` or `iterm2_with_bell` | Claude rings it. This also covers Claude's own notifications, such as permission prompts and idle input. |
| `auto` (default) | No channel works inside tmux, so the adapter rings the pane's bell itself. You get completion bells only. |
| `iterm2`, `kitty`, `ghostty` | Claude sends its desktop notification. These do not set tmux's bell flag, so the adapter also rings the pane's bell. |
| `notifications_disabled` | No bell. The adapter respects this. |

Without `terminal_bell`, Claude's own notifications never reach tmux. For
example, a tab waiting on a permission prompt gets no bell. The adapter only
covers turn completion, so set `terminal_bell` to get both.

Which to choose:

- **`terminal_bell`** if you approve tool permissions by hand. Permission
  prompts, MCP input requests, and other Claude notifications ring, so a
  tab waiting on you gets a bell instead of just a cog.
- **`auto`** if Claude rarely asks you anything, for example in auto mode.
  You get one bell per finished turn and nothing else, with no setup.

`terminal_bell` also brings Claude's idle reminder: about 60 seconds after a
turn ends, Claude rings again if you haven't typed. That second bell is
Claude's, and the adapter cannot stop it. To skip it, raise the delay with
this top-level key in `~/.claude.json` (Claude's global config file, not
`settings.json`), then restart Claude:

```json
"messageIdleNotifThresholdMs": 86400000
```

The adapter needs a Claude Code version with mods support (2.1.314 or later).
See [adapter details](adapters/claude/README.md) for one-session loading,
behavior, and uninstall instructions.

### Antigravity (`agy`)

`agy` is recognized by default, but its title is static until you configure a
title command. Install the
[title adapter](adapters/antigravity/README.md). It shows a spinner while agy
works, which gives you both the running cog and the completion bell. You don't
need agy's `"notifications": true` for tmux. Antigravity support is new and
less tested than Codex and Claude.

### Other agents

Names and title patterns are configurable. For example:

```tmux
set -g @agent-status-command-pattern '^(codex|claude|agy|my-agent)$'
```

A matching name alone does not mean an agent is working. It also needs a
matching busy title or an integration that reports activity. See the
[adapter contract](docs/CONFIGURATION.md#reporting-activity-from-another-agent).
A matching busy title also gives the agent the completion bell. Bells the
agent rings itself work independently of agent recognition.

### Completion bell

When a recognized agent's title changes from busy (a spinner) to idle, the
plugin rings that pane's bell. It is a normal tmux bell, so it marks the tab
and the corner indicator like any other. In the window you are viewing, it
rings only after a turn of at least 10 seconds
(`@agent-status-viewed-bell-seconds`), so an agent's startup spinner doesn't
flash the screen. A longer turn still rings there, because inside an outer
tmux the outer one may be showing another tab. A new spinner frame never rings, and a shell's title
change after the agent exits doesn't either. tmux runs a shell command only
once per finished turn, not for every title change.

Turn it off with `set -g @agent-status-completion-bell off`, for example if
your agent already rings its own bell at completion. Claude's adapter rings
its own bell, so this setting does not affect Claude.

### Jump to a bell

Bind a key to switch to the window whose unread bell rang most recently, in
any session:

```tmux
set -g @agent-status-bell-jump-key 'B'   # prefix + B
```

Visiting a window clears its bell, so pressing the key again goes to the next
most recent bell. Set `@agent-status-bell-jump-order 'oldest'` to visit the
bell that has waited longest first instead. With no unread bells, tmux shows a
short message. No key is bound unless you set one. The key always follows
the prefix. See the [bell-jump example](examples/bell-jump.conf).

### Remote tmux over SSH

If your agents run in a tmux on another machine, the SSH tab on your local
tmux can show them like local agents. Install the plugin on both machines,
and turn on the relay **on the remote**:

```tmux
set -g @agent-status-relay on
```

The local side needs nothing. The SSH tab then stands for the whole remote
tmux, every session included:

- While any remote agent is busy, it gets the running cog and accent.
- While any remote window has an unread bell, it shows the bell. That bell
  clears when you view the window on the remote, not when you open the SSH
  tab.
- Your other local sessions see both in the corner.

The remote publishes `agents BUSY/TOTAL !BELLS ~TIME` in its terminal title. That
needs a `status-interval` between 1 and 15 on the remote. Without agents, it
uses your own `set-titles-string`. Your local tmux reads the title from any
pane running `ssh`, `mosh-client`, or `et`. If the title is more than 30
seconds old, the tab shows the stale icon, a broken link (U+F127), instead of
the cog. That usually means a hung connection.

A tab shows one icon: an unread bell, otherwise stale, otherwise running. To
also show how many remote agents are busy (`⚙ 2/3`):

```tmux
set -g @agent-status-relay-count on
```

Set this one on your local tmux.

## Choose your layout

Use the **compact preset** for automatic placement and color accents. Use
**manual mode** to insert indicators into an existing status layout.

![The same tmux theme in manual mode with icons, and compact mode with additional running and notification accents](docs/images/modes.png)

### Compact preset

```tmux
set -g @agent-status-preset 'compact'
```

It decorates your window formats and appends other-session indicators to
`status-right`, widening `status-right-length` to fit them. While prefix + s
and prefix + w are still tmux's stock `choose-tree` bindings, it adds the
session and window indicators to that tree; bindings you changed are left
alone. It preserves names, theme styling, and existing status content.
Repeated loads do not duplicate its additions, and preset `none` or
`--uninstall` undoes them.

The preset supports tmux's standard status layout. For a custom
`status-format`, use manual placement.

### Manual mode

```tmux
set -g @agent-status-preset 'none'
```

Insert these tokens into your existing formats:

| Where | Token |
|---|---|
| Window tabs | `#{E:@agent-status-window}` |
| Session picker | `#{E:@agent-status-session}` |
| Corner / other sessions | `#{E:@agent-status-other}` |

For a minimal fresh layout:

```tmux
set -g window-status-format ' #I #W#{E:@agent-status-window} '
set -g window-status-current-format ' #I #W#{E:@agent-status-window} '
set -g status-right '#{E:@agent-status-other}'
```

For an existing layout, insert the tokens rather than replacing whole lines.
Tokens include spacing and are empty when idle.
[Manual accents](examples/dark-theme.conf) and a
[session-picker example](examples/session-picker.conf) are included, plus a
[bell-jump example](examples/bell-jump.conf).

## Across sessions

A notification in a different session appears in your current session's corner.
Visiting the notified window acknowledges it; unrelated bells remain.

![A bell in the corner while another session has a notification, then no corner bell after that window is visited](docs/images/across-sessions.png)

These are native **window-level** bells. Any application can ring one. Another
client viewing the same window may acknowledge it too. A bell in the window
you are already viewing need not leave an unread marker. Ordinary SSH
disconnects preserve tmux's state; restarting the tmux server does not.

Try the bell path without an agent:

```sh
sleep 3; printf '\a'
```

Switch to another window or session before it rings. The indicator should
appear by the next status refresh. More output from the original pane must
not clear it.

## Options

Set options before the plugin loads, then reload to apply them.

| Option | Default |
|---|---|
| `@agent-status-preset` | `none`; opt into `compact` |
| `@agent-status-icons` | `nerd-font` (⚙ and the Nerd Font bell <img src="docs/images/bell.png" alt="bell" height="16">); `emoji` uses ⚙ and 🔔 |
| `@agent-status-running-icon` | From `@agent-status-icons` |
| `@agent-status-bell-icon` | From `@agent-status-icons` |
| `@agent-status-command-pattern` | `^(codex\|claude\|agy)$` |
| `@agent-status-agent-title-pattern` | `^✳ ` |
| `@agent-status-busy-title-pattern` | Braille spinner followed by a space |
| `@agent-status-running-style` | Inherit in manual mode; soft teal in compact mode |
| `@agent-status-bell-style` | Inherit in manual mode; amber in compact mode |
| `@agent-status-completion-bell` | `on`; rings a tab's bell when its agent's busy title turns idle |
| `@agent-status-viewed-bell-seconds` | `10`; in the window tmux is showing, an agent's finished turn rings only if it lasted at least this long, so a startup spinner doesn't flash the screen. Lower it when tmux runs nested and the outer tmux may be showing another tab. `0` always rings. |
| `@agent-status-followup-bell-seconds` | `30`; Claude adapter: a turn Claude starts on its own after a background task finishes rings only if it ends at least this long after the previous turn. `0` always rings. |
| `@agent-status-bell-jump-key` | Empty (no binding); a key that switches to an unread bell, pressed after the prefix, e.g. `B` |
| `@agent-status-bell-jump-order` | `newest`; which unread bell the jump key visits first, `newest` or `oldest` |
| `@agent-status-stale-icon` | From `@agent-status-icons`: a broken link (U+F127, `nf-fa-chain_broken`), or ⚠ for `emoji` |
| `@agent-status-stale-style` | Inherit in manual mode; muted red in compact mode |
| `@agent-status-relay` | `off`; on a remote tmux, publish its agents to the local tmux over SSH |
| `@agent-status-relay-count` | `off`; show remote busy/total counts next to the cog |
| `@agent-status-relay-command-pattern` | `^(ssh\|mosh-client\|et)$`; panes whose title may carry a relay |

For example:

```tmux
set -g @agent-status-running-icon '*'
set -g @agent-status-bell-icon '!'
set -g @agent-status-running-style 'bg=#30464b,fg=#cad3f5'
set -g @agent-status-bell-style 'bg=#eed49f,fg=#181926,bold'
```

Without a Nerd Font, use `set -g @agent-status-icons 'emoji'`. tmux cannot
detect the terminal's font, so the plugin cannot choose this automatically.

See [configuration details](docs/CONFIGURATION.md) for numeric state formats,
empty overrides, and integration rules.

## Upgrade or uninstall

Upgrade TPM installations with **prefix + U**. For a manual checkout, fetch
tags and check out the desired release, then reload your tmux config.

To uninstall, run this **while the plugin is still installed**:

```sh
tmux run-shell '~/.tmux/plugins/tmux-agent-status/agent-status.tmux --uninstall'
```

It restores your window and status formats, removes the completion-bell and
bell-order hooks and the bell jump key, and every `@agent-status-*` option, without restarting tmux. Then remove
the plugin's lines from `~/.tmux.conf`, plus any tokens you placed manually.
If you installed the Claude adapter, remove its symlink and restart Claude.

To keep the plugin but drop only the preset styling, set
`@agent-status-preset 'none'` and reload.

## Help

[Troubleshooting](docs/TROUBLESHOOTING.md) covers missing bells, title
detection, themes, nested tmux, terminal flashes, and known limitations.
Found a bug? [Open an issue](https://github.com/benremer/tmux-agent-status/issues).

## Development

The core is POSIX shell and tmux formats. The tests start disposable tmux
servers and never touch yours:

```sh
shellcheck -x -s sh agent-status.tmux scripts/preset.sh
python3 tests/integration.py         # TMUX_BIN=/path/to/tmux to pick a build
python3 tools/check_docs.py          # versions and local doc links
claude plugin test adapters/claude   # Claude adapter event tests
```

`tests/benchmark.py` measures format latency and server CPU with many busy
agents. The screenshots are rendered from a real tmux server; see
[docs/images](docs/images/README.md) to regenerate them.

Licensed under [MIT](LICENSE).
