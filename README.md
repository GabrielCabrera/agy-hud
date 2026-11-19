# agy-hud

[![CI](https://github.com/GabrielCabrera/agy-hud/actions/workflows/ci.yml/badge.svg)](https://github.com/GabrielCabrera/agy-hud/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Fast, zero-bloat **status bar** (`agy-statusline`) and **dynamic terminal title** (`agy-title`) scripts for [Antigravity CLI (`agy`)](https://antigravity.google/docs/cli/features). Built around a single-pass `jq` parser, lock-free cached Git lookups, responsive terminal-width layouts, and pure Bash 3.2 compatibility for both macOS and Linux.

## Preview

**Status Bar (`agy-statusline`) — Wide (`>= 130` cols):**
```text
● READY  STD │ Gemini 3.5 Pro (High) │ ━━━─────── 35% ⚡75% │  main* │ 󰚩 2/3 │  4 │  2 │  85% (5h) │  90% (wk)
```

**Status Bar (`agy-statusline`) — Medium (`100–129` cols) & Narrow (`< 100` cols):**
```text
◉ THINKING  AUTO │ Gemini 3.5 Flash │ ━━━── 62% ⚡75% │  main │  15% (3p) 1h30m
⚠︎ CONFIRM TOOL  PLAN │ Gemini 3.5 Pro │ 87% !200k │  12% (5h) 45m
```

**Dynamic Title (`agy-title`) — Tab-First Layout:**
```text
● my-repo [STD]
◉ THINKING · my-repo [AUTO] · ◈ 2 — Refactor telemetry parser
⚠︎ CONFIRM · my-repo [PLAN] · !87% — Verify deployment step
```

## Features

- **Single-pass `jq` parsing:** Extracts all JSON telemetry in one invocation using `@sh` quoting and pure-Bash rendering without redundant subshells.
- **Lock-free cached Git status:** Uses `git --no-optional-locks` with a per-user configurable TTL cache (`AGY_HUD_GIT_TTL`, default `5s`) so status refreshes never contend on `.git/index.lock`.
- **Dynamic quota-pool routing:** Automatically discovers `*-5h`, `*-weekly`, and specialized model quota pools directly from `.quota`, showing battery icons and countdown timers (`1h30m`) when thresholds drop (`<= 25%`).
- **Prompt cache hit rate:** Displays cache-read percentage (`⚡XX%`) when prompt caching metadata is present.
- **Responsive 3-tier layout:** Adapts progress bars, model labels, Git info, subagent/task/artifact counters, and weekly quota badges at `>= 130`, `100–129`, and `< 100` columns.
- **Icon presets & `NO_COLOR`:** Supports `nerd` (default for status bar), `unicode` (default for macOS-safe window titles), and strict 7-bit `ascii`, plus [`NO_COLOR`](https://no-color.org/).
- **macOS & Linux portable:** Runs out of the box on macOS stock Bash 3.2 (while opportunistically using Homebrew Bash 5+ when present for zero-fork `$EPOCHSECONDS`), and uses portable `stat` flags across BSD/macOS and GNU/Linux.

## Requirements

- **Required:** [`jq`](https://jqlang.org/) (`brew install jq` on macOS, `sudo apt install jq` on Debian/Ubuntu) and `bash` (`>= 3.2`).
- **Recommended:** Any [Nerd Font](https://www.nerdfonts.com/) (e.g. `JetBrainsMono Nerd Font`) when using the default `AGY_HUD_ICONS=nerd` preset, or set `AGY_HUD_ICONS=unicode` / `AGY_HUD_ICONS=ascii`.

## Installation

```bash
git clone https://github.com/GabrielCabrera/agy-hud.git ~/.local/share/agy-hud
~/.local/share/agy-hud/install.sh --symlink
```

By default, `install.sh` symlinks `agy-statusline` and `agy-title` into `~/.local/bin`.

Installer options:
- `--symlink` (default): symlink scripts into the target directory.
- `--copy`: copy standalone executables instead of symlinking.
- `--dir <path>`: customize installation directory (default: `~/.local/bin`).
- `--uninstall`: remove installed binaries from the target directory.

## Configuration

Add the `statusLine` and `title` blocks to `~/.gemini/antigravity-cli/settings.json` (merge into your existing file rather than replacing it):

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.local/bin/agy-statusline",
    "enabled": true
  },
  "title": {
    "type": "command",
    "command": "~/.local/bin/agy-title"
  }
}
```

## Customization

Configure behavior via standard environment variables in your shell profile (`~/.zshrc`, `~/.bashrc`, etc.):

| Variable | Default | Description |
| :--- | :--- | :--- |
| `AGY_HUD_ICONS` | `nerd` | Icon preset for `agy-statusline` (`nerd`, `unicode`, or `ascii`). |
| `AGY_HUD_TITLE_ICONS` | `unicode` (unless `AGY_HUD_ICONS=ascii`) | Icon preset override for `agy-title` (`unicode`, `ascii`, or `nerd`). Defaults to standard monochrome Unicode because macOS window title bars (`.SFNS-Regular`) lack Nerd Font PUA glyphs. |
| `AGY_HUD_WEEKLY_LABEL` | `wk` | Label suffix used for standard weekly quota pools. |
| `AGY_HUD_GIT_TTL` | `5` | Git branch/dirty cache lifetime in seconds (`0` disables caching). |
| `NO_COLOR` | unset | Set to any non-empty value to disable ANSI colors. |

## Development & Testing

Run the local regression test suite (covers fixtures, icon presets, `NO_COLOR`, Git cache behavior, installer modes, and automatic macOS Bash 3.2 verification):

```bash
./tests/run_tests.sh
```

## License

[MIT](LICENSE)
