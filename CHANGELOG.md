# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-12-30

### Added
- Authoritative `model.quota_bucket` quota-pool routing (`agy` `v1.6.5+`) in `bin/agy-statusline`, pairing `3p-*`, specialized `gemini-*-weekly`, `gemini-5h`/`gemini-weekly`, generic `<prefix>-5h`/`<prefix>-weekly`, and single non-window buckets before falling back to model-name heuristics when omitted, disabled, missing, or malformed.
- Regression tests in `tests/run_tests.sh` covering authoritative `model.quota_bucket` routing, specialized pools, generic prefix pairs, single non-window buckets, and disabled/missing/malformed fallbacks.

## [1.2.1] - 2026-12-18

### Changed
- Always render compact weekly quota reset countdowns inside the weekly badge (`(2d6h)`, `(18h)`, `(45m)`, `(arg 1d)`) whenever `reset_in_seconds > 0` in `bin/agy-statusline`, falling back to `AGY_HUD_WEEKLY_LABEL` (`(wk)`) only when no timer is active while keeping 5-hour countdowns threshold-triggered (`<= 25%`).
- Added a trailing space pad on `ICO_BAT_*` glyphs exclusively in the `nerd` icon preset in `bin/agy-statusline` for balanced spacing with wide Nerd Font battery icons.
- Updated `README.md` examples/descriptions and expanded `tests/run_tests.sh` for weekly countdown ranges and Nerd Font battery glyph padding.

## [1.2.0] - 2026-12-18

### Added
- Support for count-based quota pools (`quota.<bucket>.remaining_amount`) rendered as `<N> left (<pool>)`, with countdown timers and critical highlighting when exhausted (`0 left`), plus generic active-bucket fallback when standard `-5h`/`-weekly` buckets are absent.
- Conditional USD session cost badge (`$0.42`, `~$1.50` when `cost.estimated` is `true`, `<$0.01` for sub-cent non-zero spend) in `bin/agy-statusline` when `cost.total_usd > 0` on terminals `>= 100` columns wide.
- Regression tests in `tests/run_tests.sh` covering `waiting` subagents, symmetric `quota.<bucket>.disabled` isolation, `remaining_amount`, missing quota values, generic counted buckets, `cost` formatting/hardening, and extreme/non-finite numeric payload resilience.

### Fixed
- Included `"waiting"` subagents alongside `"running"` in `bin/agy-statusline` and `bin/agy-title` active subagent counters (`agy` `v1.5.28+`), so subagents paused on tool approval remain visible.
- Ignored quota buckets marked `"disabled": true` symmetrically across both Gemini/`Orchestrator` and 3P (`Claude`/`GPT`) model families in `bin/agy-statusline` so disabled pools never leak across quota families.
- Bounded numeric extraction in `bin/agy-statusline` and `bin/agy-title` (`jq` `num($d)`, `remaining_fraction`, `remaining_amount`, and `cost.total_usd`) against scientific-notation and non-finite (`Infinity`/`NaN`) payloads that could break Bash arithmetic.

### Changed
- Updated `README.md` Antigravity CLI status line documentation link (`docs/cli/statusline`), example model labels (`Gemini 4 Neon` / `Gemini 4 Hydrogen`), and feature descriptions.

## [1.1.1] - 2026-11-22

### Security & Hardening
- Replaced `jq @sh` + `eval` parsing in `bin/agy-statusline` and `bin/agy-title` with strict scalar type coercion and newline sentinel (`END`) verification, eliminating command injection exposure from malformed non-scalar JSON payloads.
- Sanitized ANSI CSI/OSC escape sequences and ASCII control characters (`0x00–0x1F`, `0x7F`) on untrusted JSON payload fields and fallback `git` branch names before terminal output.
- Moved the Git status cache from shared `/tmp` to a private `0700` directory (`${XDG_CACHE_HOME:-~/.cache}/agy-hud`), writing `0600` cache files atomically via `mktemp` + `mv -f` and validating ownership (`-O`) and non-symlink (`! -L`) guards on read.
- Set `AGY_HUD_NO_REEXEC=1` when re-execing into an alternate Bash binary to prevent infinite `exec` loops if a candidate path resolves to Bash 4.x.
- Replaced test fixture handles referencing a private dotfile repository name with neutral placeholder names (`@reviewer`, `/tmp/demo-project`) and added security regression tests covering injection resistance, ANSI stripping, and cache symlink/permission enforcement.

## [1.1.0] - 2026-11-21

### Fixed
- Fixed family-aware `.quota` pool routing in `bin/agy-statusline` for `Orchestrator (Neon)`, `Orchestrator (Argon)`, 3P (`Claude`/`GPT`) planners, and standalone specialized models (deriving clean `arg` labels and eliminating incorrect fallback to unused Argon pools).

### Added
- Added zero-subprocess native `.vcs.branch` / `.vcs.dirty` fast path (`git`, `jj`, `hg`) with lock-free cached `git --no-optional-locks` fallback.
- Added conditional zero-noise badges in `bin/agy-statusline` for Vim editing mode (`[NOR]`/`[INS]`/`[VIS]`/`[V-L]`), active custom `--agent` handle (`@name`, cleanly truncated on narrow terminals), queued prompt count (`»N` / `q:N`), and `INIT`/`AUTH` lifecycle states.

## [1.0.0] - 2026-11-18

### Added
- Initial public MIT release of `agy-statusline` and tab-first `agy-title` for Antigravity CLI (`agy`) with Bash 3.2 compatibility, dynamic `.quota` discovery, prompt cache hit rate, `nerd`/`unicode`/`ascii` presets, `NO_COLOR` support, `install.sh`, fixture test suite, and GitHub Actions CI.
