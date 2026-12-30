# agy-hud

[![CI](https://github.com/GabrielCabrera/agy-hud/actions/workflows/ci.yml/badge.svg)](https://github.com/GabrielCabrera/agy-hud/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Fast, zero-bloat **status bar** (`agy-statusline`) and **dynamic terminal title** (`agy-title`) scripts for [Antigravity CLI (`agy`)](https://antigravity.google/docs/cli/statusline). Built around a single-pass `jq` parser, lock-free cached Git lookups, responsive terminal-width layouts, and pure Bash 3.2 compatibility for both macOS and Linux.

## Preview

![agy-hud live status bar and dynamic terminal title demo](assets/demo.gif)

**All states & telemetry indicators (static overview):**

![agy-hud status bar and dynamic terminal title preview](assets/preview.png)

**Unicode preset (`AGY_HUD_ICONS=unicode`) — browser- & SSH-safe monochrome glyphs:**
```text
● READY ◆ STD │ Gemini 4 Neon (High) │ ━━━─────── 35% ⚡︎75% │ █ 85% (5h) │ ▦ 90% (5d)
◉ THINKING ◆ AUTO │ Gemini 4 Hydrogen (Medium) │ ━━━━━━──── 62% ⚡︎75% │ ◈ 2/3 │ ☰ 4 │ ▤ 2 │ ▆ 64% (5h) │ ▦ 72% (3d11h)
⚠︎ CONFIRM TOOL ◇ PLAN │ Gemini 4 Neon (High) │ ━━━━────── 42% │ ☰ 1 │ ▤ 1 │ ▄ 50% (5h) │ ▦ 80% (4d)
```

**ASCII preset (`AGY_HUD_ICONS=ascii`) — strict 7-bit printable ASCII:**
```text
* READY [S] STD | Gemini 4 Neon (High) | ###------- 35% c:75% | Q 85% (5h) | wk: 90% (5d)
~ THINKING | demo-project [AUTO] | sub:2 -- Refactor telemetry parser
```

**Dynamic Title (`agy-title`, default `unicode` preset) — Tab-First Layout:**
```text
● demo-project [STD]
◉ THINKING · demo-project [AUTO] · ◈ 2 — Refactor telemetry parser
⚠︎ CONFIRM · infra-app [PLAN] · !87% — Verify deployment step
```

## Features

- **Single-pass zero-`eval` `jq` parsing:** Extracts and type-checks all JSON telemetry in one invocation, stripping ANSI/control sequences with pure-Bash rendering and no `eval`.
- **Native VCS fast path with hardened Git fallback:** Uses `.vcs.branch` and `.vcs.dirty` directly from the payload when provided (zero subprocesses; supports `git`, `jj`, and `hg`), falling back to `git --no-optional-locks` with a private `0700`/`0600` atomic TTL cache (`AGY_HUD_GIT_TTL`, default `5s`).
- **Family-aware quota-pool routing:** Prefers the authoritative `model.quota_bucket` field (`agy` `v1.6.5+`) when present and enabled, falling back cleanly to model-name heuristics matching `*-5h`, `*-weekly`, specialized pools (such as Argon), 3P (Claude/GPT), and `Orchestrator` planner pairings directly from `.quota`, skipping `disabled` pools, rendering both percentage (`remaining_fraction`) and count-based (`remaining_amount`) balances, always displaying compact weekly reset countdowns inside the weekly badge (`(2d6h)`, `(18h)`, `(45m)`, `(arg 1d)`, falling back to `(wk)` when no timer is active), and showing threshold-triggered 5h countdowns (`<= 25%` or exhausted).
- **Conditional workflow telemetry (zero noise when inactive):** Automatically displays Vim editing mode (`[NOR]`/`[INS]`/`[VIS]`/`[V-L]`), active `running` and `waiting` subagents, custom `--agent` handle (`@name`, truncated cleanly on narrow terminals), queued prompt counter (`»N` / `q:N`), optional USD session cost (`cost.total_usd`, prefixed with `~` when estimated), and `INIT`/`AUTH` lifecycle badges when present in the JSON payload.
- **Prompt cache hit rate:** Displays cache-read percentage (`⚡︎XX%`) when prompt caching metadata is present.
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
| `AGY_HUD_WEEKLY_LABEL` | `wk` | Fallback label used for standard weekly quota pools when no reset countdown is active. |
| `AGY_HUD_GIT_TTL` | `5` | Git branch/dirty cache lifetime in seconds (`0` disables caching). |
| `NO_COLOR` | unset | Set to any non-empty value to disable ANSI colors. |

## Development & Testing

Run the local regression test suite (covers fixtures, icon presets, `NO_COLOR`, Git cache behavior, installer modes, and automatic macOS Bash 3.2 verification):

```bash
./tests/run_tests.sh
```

## License

[MIT](LICENSE)
