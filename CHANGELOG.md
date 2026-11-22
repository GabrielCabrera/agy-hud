# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
