#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATUSLINE="${ROOT_DIR}/bin/agy-statusline"
TITLE_BIN="${ROOT_DIR}/bin/agy-title"
INSTALLER="${ROOT_DIR}/install.sh"
FIXTURES="${ROOT_DIR}/tests/fixtures"

TMP_TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST_DIR"' EXIT
export TMPDIR="${TMP_TEST_DIR}/tmp"
mkdir -p "$TMPDIR"

PASS=0
FAIL=0

pass() {
  PASS=$(( PASS + 1 ))
}

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  FAIL=$(( FAIL + 1 ))
}

assert_contains() {
  local label needle haystack
  label="$1"
  needle="$2"
  haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    pass
  else
    fail "${label}: expected to contain '${needle}', got '${haystack}'"
  fi
}

assert_not_contains() {
  local label needle haystack
  label="$1"
  needle="$2"
  haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    fail "${label}: expected NOT to contain '${needle}', got '${haystack}'"
  else
    pass
  fi
}

assert_no_ansi() {
  local label out esc
  label="$1"
  out="$2"
  esc=$'\033'
  if [[ "$out" == *"$esc"* ]]; then
    fail "${label}: unexpected ANSI escape sequence with NO_COLOR=1"
  else
    pass
  fi
}

assert_pure_ascii() {
  local label out
  label="$1"
  out="$2"
  if printf '%s' "$out" | LC_ALL=C grep -q '[^ -~]'; then
    fail "${label}: non-ASCII byte found in ASCII mode output: '${out}'"
  else
    pass
  fi
}

run_suite() {
  local out

  # 1. Idle fixture
  out="$("$STATUSLINE" < "${FIXTURES}/idle.json")"
  assert_contains "idle state" "READY" "$out"
  assert_contains "idle model+effort" "Gemini 3.5 Pro (High)" "$out"
  assert_contains "idle ctx" "35%" "$out"
  assert_contains "idle cache" "75%" "$out"
  assert_contains "idle q1" "85% (5h)" "$out"
  assert_contains "idle q2" "90% (wk)" "$out"

  out="$("$TITLE_BIN" < "${FIXTURES}/idle.json")"
  assert_contains "idle title proj" "demo-project [STD]" "$out"
  assert_not_contains "idle title omits READY" "READY" "$out"

  # 2. Working + subagents + tasks + artifacts + title
  out="$("$STATUSLINE" < "${FIXTURES}/working_subagents.json")"
  assert_contains "working state" "THINKING" "$out"
  assert_contains "working mode" "AUTO" "$out"
  assert_contains "working subagents" "2/3" "$out"
  assert_contains "working tasks" "4" "$out"
  assert_contains "working artifacts" "2" "$out"
  assert_contains "working ctx" "62%" "$out"

  out="$("$TITLE_BIN" < "${FIXTURES}/working_subagents.json")"
  assert_contains "working title" "THINKING" "$out"
  assert_contains "working title mode" "[AUTO]" "$out"
  assert_contains "working title subagents" "2" "$out"
  assert_contains "working title text" "Refactor telemetry parser" "$out"
  assert_not_contains "default title avoids nerd PUA" $'\xf3\xb0\x9a\xa9' "$out"

  # 3. Confirm tool + plan mode + sandbox off
  out="$("$STATUSLINE" < "${FIXTURES}/confirm_tool.json")"
  assert_contains "confirm state" "CONFIRM TOOL" "$out"
  assert_contains "confirm mode" "PLAN" "$out"

  out="$("$TITLE_BIN" < "${FIXTURES}/confirm_tool.json")"
  assert_contains "confirm title" "CONFIRM" "$out"
  assert_contains "confirm title proj" "infra-app [PLAN]" "$out"

  # 4. Exceeds 200k + reviewing + accept-edits
  out="$("$STATUSLINE" < "${FIXTURES}/high_context_200k.json")"
  assert_contains "high ctx state" "REVIEW" "$out"
  assert_contains "high ctx mode" "ACCEPT" "$out"
  assert_contains "high ctx !200k" "!200k" "$out"
  assert_contains "high ctx pct" "87%" "$out"

  out="$("$TITLE_BIN" < "${FIXTURES}/high_context_200k.json")"
  assert_contains "high ctx title alert" "!87%" "$out"

  # 5. Narrow terminal (<100 cols)
  out="$("$STATUSLINE" < "${FIXTURES}/narrow_terminal.json")"
  assert_contains "narrow stripped model" "Gemini 3.5 Pro" "$out"
  assert_not_contains "narrow strips effort" "(High)" "$out"
  assert_not_contains "narrow hides cache" "75%" "$out"
  assert_not_contains "narrow hides subagents" "1/1" "$out"

  # 6. 3P low quota with countdown timers
  out="$("$STATUSLINE" < "${FIXTURES}/quota_low_3p.json")"
  assert_contains "3p primary" "15% (3p)" "$out"
  assert_contains "3p primary timer" "1h30m" "$out"
  assert_contains "3p weekly" "12% (wk)" "$out"
  assert_contains "3p weekly timer" "2d0h" "$out"

  # 7. Dynamic orchestrator specialized quota pool discovery
  out="$("$STATUSLINE" < "${FIXTURES}/orchestrator_specialized_quota.json")"
  assert_contains "orch primary" "65% (5h)" "$out"
  assert_contains "orch dynamic alt pool" "20% (arg)" "$out"
  assert_not_contains "orch strips internal wtu token" "wtu" "$out"
  assert_contains "orch arg timer" "1d0h" "$out"

  # 8. Malformed JSON and empty stdin fallback
  out="$("$STATUSLINE" < "${FIXTURES}/malformed.json")"
  assert_contains "malformed status fallback" "READY" "$out"
  assert_contains "malformed model fallback" "No Model" "$out"

  out="$("$TITLE_BIN" < "${FIXTURES}/malformed.json")"
  assert_contains "malformed title fallback" "agy [STD]" "$out"

  out="$(printf '' | "$STATUSLINE")"
  assert_contains "empty stdin status" "READY" "$out"

  out="$(printf '' | "$TITLE_BIN")"
  assert_contains "empty stdin title" "agy [STD]" "$out"

  # 9. Icon presets & NO_COLOR & custom weekly label
  out="$(NO_COLOR=1 AGY_HUD_ICONS=unicode "$STATUSLINE" < "${FIXTURES}/working_subagents.json")"
  assert_no_ansi "unicode NO_COLOR status" "$out"
  assert_contains "unicode preset glyph" $'\xe2\x97\x89' "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" < "${FIXTURES}/working_subagents.json")"
  assert_no_ansi "ascii NO_COLOR status" "$out"
  assert_pure_ascii "ascii pure bytes status" "$out"
  assert_contains "ascii pipe sep" "|" "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$TITLE_BIN" < "${FIXTURES}/working_subagents.json")"
  assert_no_ansi "ascii NO_COLOR title" "$out"
  assert_pure_ascii "ascii pure bytes title" "$out"
  assert_contains "ascii title sub" "sub:2" "$out"

  out="$(AGY_HUD_WEEKLY_LABEL=sem "$STATUSLINE" < "${FIXTURES}/idle.json")"
  assert_contains "custom weekly label" "90% (sem)" "$out"

  # 10. Real temporary git repo (branch + dirty star + cache isolation)
  if command -v git >/dev/null 2>&1; then
    local repo_dir payload
    repo_dir="${TMP_TEST_DIR}/git-repo"
    mkdir -p "$repo_dir"
    git -C "$repo_dir" init -q -b main
    git -C "$repo_dir" config user.name "CI"
    git -C "$repo_dir" config user.email "ci@example.com"
    printf 'hello\n' > "${repo_dir}/file.txt"
    git -C "$repo_dir" add file.txt
    git -C "$repo_dir" commit -q -m "init"

    payload="$(jq -c --arg d "$repo_dir" '.workspace.current_dir = $d | .cwd = $d' "${FIXTURES}/idle.json")"
    out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" <<< "$payload")"
    assert_contains "git clean branch" "git: main" "$out"
    assert_not_contains "git clean not dirty" "main*" "$out"

    printf 'dirty\n' >> "${repo_dir}/file.txt"
    out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii AGY_HUD_GIT_TTL=0 "$STATUSLINE" <<< "$payload")"
    assert_contains "git dirty star" "git: main*" "$out"
  fi

  # 11. Orchestrator (Neon) ignores unmatching Argon pool and uses gemini-weekly
  out="$("$STATUSLINE" < "${FIXTURES}/orchestrator_neon_quota.json")"
  assert_contains "orch neon primary" "97% (5h)" "$out"
  assert_contains "orch neon weekly" "82% (wk)" "$out"
  assert_not_contains "orch neon ignores wtu" "wtu" "$out"
  assert_not_contains "orch neon ignores arg" "arg" "$out"

  # 12. Orchestrator with 3P (Claude) planner routes to 3p-5h and 3p-weekly
  out="$("$STATUSLINE" < "${FIXTURES}/orchestrator_3p_quota.json")"
  assert_contains "orch 3p primary" "45% (3p)" "$out"
  assert_contains "orch 3p weekly" "60% (wk)" "$out"
  assert_not_contains "orch 3p avoids gemini 5h" "(5h)" "$out"
  assert_not_contains "orch 3p avoids arg" "(arg)" "$out"

  # 13. Standalone Gemini 4 Argon routes to specialized Argon pool
  payload="$(jq -c '.model = { "id": "gemini-4-argon-high", "display_name": "Gemini 4 Argon (High)" }' "${FIXTURES}/orchestrator_neon_quota.json")"
  out="$("$STATUSLINE" <<< "$payload")"
  assert_contains "argon standalone primary" "97% (5h)" "$out"
  assert_contains "argon standalone weekly" "100% (arg)" "$out"

  # 14. Conditional Vim mode, custom agent, queued prompts, and native VCS fast path
  out="$("$STATUSLINE" < "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_contains "custom agent handle" "@jarvis" "$out"
  assert_contains "vim visual line badge" "[V-L]" "$out"
  assert_contains "native vcs branch" "feat/hud-v1.1" "$out"
  assert_contains "native vcs dirty star" $'\033[33m*' "$out"
  assert_contains "nerd queued prompt badge" $'\xef\x84\x812' "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=unicode "$STATUSLINE" < "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_no_ansi "unicode vim/queue NO_COLOR" "$out"
  assert_contains "unicode vcs dirty branch" "feat/hud-v1.1*" "$out"
  assert_contains "unicode queued prompt badge" $'\xc2\xbb2' "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" < "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_no_ansi "ascii vim/queue NO_COLOR" "$out"
  assert_pure_ascii "ascii vim/queue pure bytes" "$out"
  assert_contains "ascii custom agent handle" "@jarvis" "$out"
  assert_contains "ascii vim visual line badge" "[V-L]" "$out"
  assert_contains "ascii vcs dirty branch" "git: feat/hud-v1.1*" "$out"
  assert_contains "ascii queued prompt badge" "q:2" "$out"

  payload="$(jq -c '.vim.mode = "NORMAL"' "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_contains "vim NORMAL badge" "[NOR]" "$("$STATUSLINE" <<< "$payload")"
  payload="$(jq -c '.vim.mode = "INSERT"' "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_contains "vim INSERT badge" "[INS]" "$("$STATUSLINE" <<< "$payload")"
  payload="$(jq -c '.vim.mode = "VISUAL"' "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_contains "vim VISUAL badge" "[VIS]" "$("$STATUSLINE" <<< "$payload")"

  payload="$(jq -c '.terminal_width = 85 | .agent.name = "very-long-custom-agent-name"' "${FIXTURES}/vim_agent_queue_vcs.json")"
  out="$("$STATUSLINE" <<< "$payload")"
  assert_contains "narrow truncated agent handle" "@very-long-cus~" "$out"

  # 15. Explicit initializing and authenticating lifecycle states
  payload="$(jq -c '.agent_state = "initializing"' "${FIXTURES}/idle.json")"
  assert_contains "initializing state badge" "INIT" "$("$STATUSLINE" <<< "$payload")"
  payload="$(jq -c '.agent_state = "authenticating"' "${FIXTURES}/idle.json")"
  assert_contains "authenticating state badge" "AUTH" "$("$STATUSLINE" <<< "$payload")"
}

run_installer_tests() {
  local bin_dir
  bin_dir="${TMP_TEST_DIR}/bin"

  "$INSTALLER" --symlink --dir "$bin_dir" >/dev/null
  if [[ -L "${bin_dir}/agy-statusline" && -L "${bin_dir}/agy-title" ]]; then
    pass
  else
    fail "installer --symlink did not create expected symlinks"
  fi

  "$INSTALLER" --uninstall --dir "$bin_dir" >/dev/null
  if [[ ! -e "${bin_dir}/agy-statusline" && ! -e "${bin_dir}/agy-title" ]]; then
    pass
  else
    fail "installer --uninstall did not remove symlinks"
  fi

  "$INSTALLER" --copy --dir "$bin_dir" >/dev/null
  if [[ -x "${bin_dir}/agy-statusline" && ! -L "${bin_dir}/agy-statusline" ]]; then
    pass
  else
    fail "installer --copy did not install regular executables"
  fi

  "$INSTALLER" --uninstall --dir "$bin_dir" >/dev/null
}

printf 'Running agy-hud test suite (Bash %s)...\n' "${BASH_VERSION}"
run_suite
run_installer_tests

if [[ -z "${AGY_HUD_TEST_BASH32:-}" && -x /bin/bash ]]; then
  _sys_bash_major="$(/bin/bash -c 'echo "${BASH_VERSINFO[0]}"')"
  if (( _sys_bash_major < 5 )); then
    printf 'Re-running suite directly under /bin/bash (Bash %s.x, AGY_HUD_NO_REEXEC=1)...\n' "$_sys_bash_major"
    if AGY_HUD_TEST_BASH32=1 AGY_HUD_NO_REEXEC=1 /bin/bash "$0"; then
      pass
    else
      fail "/bin/bash 3.x compatibility run failed"
    fi
  fi
fi

printf 'Results: %d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
