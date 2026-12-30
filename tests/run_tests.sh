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
export XDG_CACHE_HOME="${TMP_TEST_DIR}/cache"
mkdir -p "$TMPDIR" "$XDG_CACHE_HOME"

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

file_mode() {
  case "${OSTYPE:-}" in
    darwin*|freebsd*|openbsd*|netbsd*)
      stat -f %Lp "$1" 2>/dev/null || echo ""
      ;;
    *)
      stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1" 2>/dev/null || echo ""
      ;;
  esac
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
  assert_contains "idle q2" "90% (5d)" "$out"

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
  assert_contains "3p weekly" "12% (2d)" "$out"
  assert_not_contains "3p weekly drops zero hours" "2d0h" "$out"
  assert_not_contains "3p weekly replaces wk label" "12% (wk)" "$out"

  # 7. Dynamic orchestrator specialized quota pool discovery
  out="$("$STATUSLINE" < "${FIXTURES}/orchestrator_specialized_quota.json")"
  assert_contains "orch primary" "65% (5h)" "$out"
  assert_contains "orch dynamic alt pool" "20% (arg 1d)" "$out"
  assert_not_contains "orch strips internal wtu token" "wtu" "$out"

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

  local sem_payload
  sem_payload="$(jq -c '.quota["gemini-weekly"].reset_in_seconds = 0' "${FIXTURES}/idle.json")"
  out="$(AGY_HUD_WEEKLY_LABEL=sem "$STATUSLINE" <<< "$sem_payload")"
  assert_contains "custom weekly label fallback" "90% (sem)" "$out"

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
  assert_contains "orch neon weekly" "82% (6d14h)" "$out"
  assert_not_contains "orch neon ignores wtu" "wtu" "$out"
  assert_not_contains "orch neon ignores arg" "arg" "$out"

  # 12. Orchestrator with 3P (Claude) planner routes to 3p-5h and 3p-weekly
  out="$("$STATUSLINE" < "${FIXTURES}/orchestrator_3p_quota.json")"
  assert_contains "orch 3p primary" "45% (3p)" "$out"
  assert_contains "orch 3p weekly" "60% (2d7h)" "$out"
  assert_not_contains "orch 3p avoids gemini 5h" "(5h)" "$out"
  assert_not_contains "orch 3p avoids arg" "(arg)" "$out"

  # 13. Standalone Gemini 4 Argon routes to specialized Argon pool
  payload="$(jq -c '.model = { "id": "gemini-4-argon-high", "display_name": "Gemini 4 Argon (High)" }' "${FIXTURES}/orchestrator_neon_quota.json")"
  out="$("$STATUSLINE" <<< "$payload")"
  assert_contains "argon standalone primary" "97% (5h)" "$out"
  assert_contains "argon standalone weekly" "100% (arg 7d)" "$out"

  # 14. Conditional Vim mode, custom agent, queued prompts, and native VCS fast path
  out="$("$STATUSLINE" < "${FIXTURES}/vim_agent_queue_vcs.json")"
  assert_contains "custom agent handle" "@reviewer" "$out"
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
  assert_contains "ascii custom agent handle" "@reviewer" "$out"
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

  # 16. Zero-eval command injection & non-object JSON defense
  local pwn_marker inject_payload
  pwn_marker="${TMP_TEST_DIR}/pwned"
  inject_payload="$(jq -nc --arg p "$pwn_marker" '{
    agent_state: ["x", ("touch " + $p)],
    cycle_mode: ["y", ("touch " + $p)],
    model: { display_name: ["m", ("touch " + $p)], effort: ["e", ("touch " + $p)] },
    agent: { name: ["a", ("touch " + $p)] },
    vim: { mode: ["v", ("touch " + $p)] },
    vcs: { type: ["git", ("touch " + $p)], branch: ["main", ("touch " + $p)], dirty: ["true"] },
    workspace: { current_dir: ["c", ("touch " + $p)], project_dir: ["p", ("touch " + $p)] },
    conversation_title: ["t", ("touch " + $p)],
    sandbox: "invalid",
    quota: "invalid",
    subagents: "invalid"
  }')"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$inject_payload")"
  assert_contains "injection payload safe statusline fallback" "READY" "$out"
  assert_contains "injection payload safe model fallback" "No Model" "$out"
  if [[ ! -e "$pwn_marker" ]]; then
    pass
  else
    fail "statusline command injection succeeded via JSON array"
  fi

  out="$("$TITLE_BIN" <<< "$inject_payload")"
  assert_contains "injection payload safe title fallback" "agy [STD]" "$out"
  if [[ ! -e "$pwn_marker" ]]; then
    pass
  else
    fail "title command injection succeeded via JSON array"
  fi

  for non_obj in '[]' 'null' '"hello"' '123'; do
    out="$(NO_COLOR=1 "$STATUSLINE" <<< "$non_obj")"
    assert_contains "non-object ${non_obj} statusline fallback" "READY" "$out"
    out="$("$TITLE_BIN" <<< "$non_obj")"
    assert_contains "non-object ${non_obj} title fallback" "agy [STD]" "$out"
  done

  # 17. ANSI CSI/OSC and ASCII control-character sanitization
  local dirty_payload line_cnt
  dirty_payload="$(printf '{"agent_state":"working","agent":{"name":"\\u001b[31mEvilAgent\\u001b[0m\\nTwo\\r"},"model":{"display_name":"\\u001b[32mNeon\\u001b[0m\\nModel"},"vcs":{"type":"git","branch":"feat/\\u001b[31mred\\u001b[0m\\nline"},"conversation_title":"\\u001b]0;spoof\\u0007Clean\\nTitle","workspace":{"project_dir":"/tmp/app"}}')"
  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" <<< "$dirty_payload")"
  assert_no_ansi "sanitized statusline strips CSI" "$out"
  assert_contains "sanitized agent name" "@EvilAgentTwo" "$out"
  assert_contains "sanitized model name" "NeonModel" "$out"
  assert_contains "sanitized branch name" "feat/redline" "$out"
  line_cnt="$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
  if [[ "$line_cnt" -eq 1 ]]; then
    pass
  else
    fail "sanitized statusline emitted multiple lines ($line_cnt)"
  fi

  out="$("$TITLE_BIN" <<< "$dirty_payload")"
  assert_no_ansi "sanitized title strips OSC" "$out"
  assert_not_contains "sanitized title drops OSC payload" "spoof" "$out"
  assert_contains "sanitized title preserves readable text" "CleanTitle" "$out"

  # 18. Private 0700/0600 Git cache permissions & symlink defense
  if command -v git >/dev/null 2>&1; then
    local cache_dir cache_repo cache_key cache_file decoy dir_mode file_perm cache_payload
    cache_repo="${TMP_TEST_DIR}/cache-git-repo"
    mkdir -p "$cache_repo"
    git -C "$cache_repo" init -q -b main
    git -C "$cache_repo" config user.name "CI"
    git -C "$cache_repo" config user.email "ci@example.com"
    printf 'cache\n' > "${cache_repo}/file.txt"
    git -C "$cache_repo" add file.txt
    git -C "$cache_repo" commit -q -m "init"
    printf 'dirty\n' >> "${cache_repo}/file.txt"

    cache_payload="$(jq -c --arg d "$cache_repo" '.workspace.current_dir = $d | .cwd = $d' "${FIXTURES}/idle.json")"
    out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii AGY_HUD_GIT_TTL=60 "$STATUSLINE" <<< "$cache_payload")"
    assert_contains "private cache git branch" "git: main*" "$out"

    cache_dir="${XDG_CACHE_HOME}/agy-hud"
    dir_mode="$(file_mode "$cache_dir")"
    if [[ "$dir_mode" == "700" ]]; then
      pass
    else
      fail "cache directory mode expected 700, got '${dir_mode}'"
    fi

    cache_key="${cache_repo//[^a-zA-Z0-9_-]/_}_ascii_nc"
    cache_file="${cache_dir}/git_${cache_key}"
    file_perm="$(file_mode "$cache_file")"
    if [[ "$file_perm" == "600" ]]; then
      pass
    else
      fail "cache file mode expected 600, got '${file_perm}'"
    fi

    decoy="${TMP_TEST_DIR}/poisoned_branch"
    printf ' | git: POISONED_BRANCH' > "$decoy"
    rm -f "$cache_file"
    ln -s "$decoy" "$cache_file"

    out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii AGY_HUD_GIT_TTL=60 "$STATUSLINE" <<< "$cache_payload")"
    assert_not_contains "symlink cache ignored" "POISONED_BRANCH" "$out"
    assert_contains "symlink cache recovers real git branch" "git: main*" "$out"
  fi

  # 19. Waiting subagents counted alongside running subagents
  payload="$(jq -c '.subagents = [
    {"id":"sub-1","status":"running"},
    {"id":"sub-2","status":"waiting"},
    {"id":"sub-3","status":"completed"}
  ]' "${FIXTURES}/working_subagents.json")"
  out="$("$STATUSLINE" <<< "$payload")"
  assert_contains "mixed running+waiting statusline" "2/3" "$out"
  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$TITLE_BIN" <<< "$payload")"
  assert_contains "mixed running+waiting title" "sub:2" "$out"

  payload="$(jq -c '.subagents = [{"id":"sub-1","status":"waiting"}]' "${FIXTURES}/working_subagents.json")"
  out="$("$STATUSLINE" <<< "$payload")"
  assert_contains "solo waiting statusline" "1/1" "$out"
  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$TITLE_BIN" <<< "$payload")"
  assert_contains "solo waiting title" "sub:1" "$out"

  # 20. Quota disabled pools, remaining_amount, missing data, and generic counted bucket
  payload="$(jq -c '.quota = {
    "gemini-5h": {"remaining_fraction": 0.50, "reset_in_seconds": 3600, "disabled": true},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000},
    "3p-5h": {"remaining_fraction": 0.99, "reset_in_seconds": 3600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_not_contains "disabled gemini-5h omitted" "(5h)" "$out"
  assert_not_contains "disabled gemini-5h does not leak 3p" "(3p)" "$out"
  assert_contains "active gemini-weekly preserved" "90% (5d)" "$out"

  payload="$(jq -c '.model = {"id": "claude-sonnet", "display_name": "Claude Sonnet"} | .quota = {
    "3p-5h": {"remaining_fraction": 0.50, "reset_in_seconds": 3600, "disabled": true},
    "gemini-5h": {"remaining_fraction": 0.99, "reset_in_seconds": 3600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_not_contains "disabled 3p-5h omitted" "(3p)" "$out"
  assert_not_contains "disabled 3p-5h does not leak gemini" "(5h)" "$out"

  payload="$(jq -c '.quota = {
    "gemini-5h": {"remaining_amount": 42, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" <<< "$payload")"
  assert_pure_ascii "counted quota pure ascii" "$out"
  assert_contains "counted primary quota" "42 left (5h)" "$out"

  payload="$(jq -c '.quota = {
    "gemini-5h": {"remaining_amount": 0, "reset_in_seconds": 5400},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "exhausted counted primary" "0 left (5h)" "$out"
  assert_contains "exhausted counted primary timer" "1h30m" "$out"

  payload="$(jq -c '.terminal_width = 100 | .quota = {
    "gemini-weekly": {"remaining_amount": 0, "reset_in_seconds": 7200}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "exhausted counted weekly shown at 100 cols" "0 left (2h)" "$out"

  payload="$(jq -c '.quota = {
    "gemini-5h": {"reset_in_seconds": 3600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_not_contains "missing quota omits 0%" "0% (5h)" "$out"
  assert_not_contains "missing quota omits left" "left" "$out"

  payload="$(jq -c '.quota = {
    "daily": {"remaining_amount": 15, "reset_in_seconds": 3600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "generic counted bucket" "15 left (daily)" "$out"

  # 21. Optional USD session cost badge & hardening
  payload="$(jq -c '.cost = {"total_usd": 0.4213, "subagent_usd": 0, "estimated": false}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" <<< "$payload")"
  assert_pure_ascii "cost pure ascii" "$out"
  assert_contains "exact usd cost" "\$0.42" "$out"
  assert_not_contains "exact usd cost omits tilde" "~\$0.42" "$out"

  payload="$(jq -c '.cost = {"total_usd": 1.5, "estimated": true}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "estimated usd cost" "~\$1.50" "$out"

  payload="$(jq -c '.cost = {"total_usd": 0.004, "estimated": false}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "sub-cent usd cost" "<\$0.01" "$out"

  payload="$(jq -c '.cost = {"total_usd": 0, "estimated": false}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_not_contains "zero cost hidden" '$' "$out"

  payload="$(jq -c '.terminal_width = 85 | .cost = {"total_usd": 0.4213, "estimated": false}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_not_contains "narrow terminal hides cost" '$' "$out"

  local bad_cost
  for bad_cost in '{"total_usd":-5}' '{"total_usd":"0.5"}' '{"total_usd":1e30}' '"invalid"'; do
    payload="$(jq -c --argjson c "$bad_cost" '.cost = $c' "${FIXTURES}/idle.json")"
    out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
    assert_contains "malformed cost ${bad_cost} stays alive" "READY" "$out"
    assert_not_contains "malformed cost ${bad_cost} omitted" '$' "$out"
  done

  # 22. Extreme/non-finite numeric payload resilience
  local extreme_payload
  extreme_payload='{"agent_state":"idle","model":{"display_name":"Gemini 4 Neon"},"context_window":{"used_percentage":1e30,"current_usage":{"input_tokens":1e400,"cache_read_input_tokens":1e400}},"quota":{"gemini-5h":{"remaining_amount":1e30},"gemini-weekly":{"remaining_fraction":1e30}},"workspace":{"project_dir":"/tmp/demo-project","current_dir":"/tmp/demo-project"},"terminal_width":160}'
  if out="$(NO_COLOR=1 "$STATUSLINE" <<< "$extreme_payload" 2>&1)"; then
    pass
  else
    fail "extreme numeric payload caused non-zero exit in statusline: '${out}'"
  fi
  assert_contains "extreme numeric statusline ready" "READY" "$out"
  assert_contains "extreme numeric statusline clamps pct" "0%" "$out"
  assert_not_contains "extreme numeric statusline omits 5h" "(5h)" "$out"
  assert_not_contains "extreme numeric statusline omits wk" "(wk)" "$out"
  assert_not_contains "extreme numeric statusline clean stderr" "unbound variable" "$out"

  if out="$("$TITLE_BIN" <<< "$extreme_payload" 2>&1)"; then
    pass
  else
    fail "extreme numeric payload caused non-zero exit in title: '${out}'"
  fi
  assert_contains "extreme numeric title safe output" "demo-project [STD]" "$out"

  # 23. Always-visible weekly reset countdown & Nerd Font wide battery icon pad
  payload="$(jq -c '.quota["gemini-weekly"] = {"remaining_fraction": 0.48, "reset_in_seconds": 194400}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "weekly 2d6h countdown" "48% (2d6h)" "$out"
  assert_not_contains "weekly countdown omits hourglass icon" $'\xef\x89\x92' "$out"

  payload="$(jq -c '.quota["gemini-weekly"] = {"remaining_fraction": 0.48, "reset_in_seconds": 64800}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "weekly hours countdown" "48% (18h)" "$out"

  payload="$(jq -c '.quota["gemini-weekly"] = {"remaining_fraction": 0.48, "reset_in_seconds": 5400}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "weekly omits minutes >= 1h" "48% (1h)" "$out"
  assert_not_contains "weekly omits 1h30m minutes" "1h30m" "$out"

  payload="$(jq -c '.quota["gemini-weekly"] = {"remaining_fraction": 0.48, "reset_in_seconds": 2700}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "weekly sub-hour shows minutes" "48% (45m)" "$out"

  payload="$(jq -c '.quota["gemini-weekly"] = {"remaining_fraction": 1.0, "reset_in_seconds": 0}' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "weekly without timer falls back to wk" "100% (wk)" "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=nerd "$STATUSLINE" < "${FIXTURES}/idle.json")"
  assert_contains "nerd preset pads wide battery icon" $'\xef\x89\x80  85% (5h)' "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=unicode "$STATUSLINE" < "${FIXTURES}/idle.json")"
  assert_contains "unicode preset keeps single space after battery" $'\xe2\x96\x88 85% (5h)' "$out"
  assert_not_contains "unicode preset avoids double space" $'\xe2\x96\x88  85% (5h)' "$out"

  out="$(NO_COLOR=1 AGY_HUD_ICONS=ascii "$STATUSLINE" < "${FIXTURES}/idle.json")"
  assert_contains "ascii preset keeps single space after battery" "Q 85% (5h)" "$out"
  assert_not_contains "ascii preset avoids double space" "Q  85% (5h)" "$out"

  # 24. Authoritative model.quota_bucket routing (agy v1.6.5+)
  payload="$(jq -c '.model = {"id": "partner-new-1", "display_name": "New Partner Model", "quota_bucket": "3p-5h"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.99, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.95, "reset_in_seconds": 432000},
    "3p-5h": {"remaining_fraction": 0.35, "reset_in_seconds": 3600},
    "3p-weekly": {"remaining_fraction": 0.55, "reset_in_seconds": 172800}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket 3p primary" "35% (3p)" "$out"
  assert_contains "quota_bucket 3p weekly" "55% (2d)" "$out"
  assert_not_contains "quota_bucket 3p omits gemini 5h" "(5h)" "$out"

  payload="$(jq -c '.model = {"id": "orch-ent", "display_name": "Orchestrator (Enterprise)", "quota_bucket": "gemini-argon-weekly"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.80, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000},
    "gemini-argon-weekly": {"remaining_fraction": 0.25, "reset_in_seconds": 86400}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket spec primary" "80% (5h)" "$out"
  assert_contains "quota_bucket spec weekly" "25% (arg 1d)" "$out"

  payload="$(jq -c '.model = {"id": "gemini-4-argon-high", "display_name": "Gemini 4 Argon (High)", "quota_bucket": "gemini-5h"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.40, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000},
    "gemini-argon-weekly": {"remaining_fraction": 0.70, "reset_in_seconds": 259200}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket gemini-5h keeps spec primary" "40% (5h)" "$out"
  assert_contains "quota_bucket gemini-5h preserves spec weekly" "70% (arg 3d)" "$out"

  payload="$(jq -c '.model = {"id": "orchestrator-neon", "display_name": "Orchestrator (Neon)", "quota_bucket": "gemini-weekly"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.90, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.60, "reset_in_seconds": 259200},
    "gemini-argon-weekly": {"remaining_fraction": 1.00, "reset_in_seconds": 604800}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket gemini-weekly primary" "90% (5h)" "$out"
  assert_contains "quota_bucket gemini-weekly avoids argon" "60% (3d)" "$out"
  assert_not_contains "quota_bucket gemini-weekly omits arg" "arg" "$out"

  payload="$(jq -c '.model = {"id": "custom-model", "display_name": "Custom Model", "quota_bucket": "partner-weekly"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.99, "reset_in_seconds": 3600},
    "partner-5h": {"remaining_fraction": 0.50, "reset_in_seconds": 3600},
    "partner-weekly": {"remaining_fraction": 0.30, "reset_in_seconds": 172800}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket generic prefix 5h" "50% (5h)" "$out"
  assert_contains "quota_bucket generic prefix weekly" "30% (2d)" "$out"
  assert_not_contains "quota_bucket generic prefix ignores gemini" "99% (5h)" "$out"

  payload="$(jq -c '.model = {"id": "ent-model", "display_name": "Enterprise Model", "quota_bucket": "daily"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.99, "reset_in_seconds": 3600},
    "daily": {"remaining_amount": 12, "reset_in_seconds": 3600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "quota_bucket single non-window bucket" "12 left (daily)" "$out"
  assert_not_contains "quota_bucket single omits 5h" "(5h)" "$out"

  payload="$(jq -c '.model = {"id": "gemini-4-neon", "display_name": "Gemini 4 Neon", "quota_bucket": "3p-5h"} | .quota = {
    "3p-5h": {"remaining_fraction": 0.10, "reset_in_seconds": 3600, "disabled": true},
    "gemini-5h": {"remaining_fraction": 0.88, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.77, "reset_in_seconds": 345600}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "disabled quota_bucket falls back to gemini 5h" "88% (5h)" "$out"
  assert_contains "disabled quota_bucket falls back to gemini weekly" "77% (4d)" "$out"
  assert_not_contains "disabled quota_bucket does not leak 3p" "(3p)" "$out"

  payload="$(jq -c '.model = {"id": "gemini-4-neon", "display_name": "Gemini 4 Neon", "quota_bucket": "missing-pool"} | .quota = {
    "gemini-5h": {"remaining_fraction": 0.85, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.90, "reset_in_seconds": 432000}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "missing quota_bucket falls back cleanly" "85% (5h)" "$out"

  payload="$(jq -c '.model = {"id": "gemini-4-neon", "display_name": "Gemini 4 Neon", "quota_bucket": ["3p-5h", "bad"]} | .quota = {
    "3p-5h": {"remaining_fraction": 0.10, "reset_in_seconds": 3600},
    "gemini-5h": {"remaining_fraction": 0.82, "reset_in_seconds": 3600},
    "gemini-weekly": {"remaining_fraction": 0.91, "reset_in_seconds": 432000}
  }' "${FIXTURES}/idle.json")"
  out="$(NO_COLOR=1 "$STATUSLINE" <<< "$payload")"
  assert_contains "malformed quota_bucket falls back cleanly" "82% (5h)" "$out"
  assert_not_contains "malformed quota_bucket ignores array entry" "(3p)" "$out"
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
