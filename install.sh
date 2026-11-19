#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${HOME}/.local/bin"
MODE="symlink"

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall agy-statusline and agy-title for Antigravity CLI (agy).

Options:
  --symlink       Install symlinks pointing to this repository (default)
  --copy          Copy executable files into the target directory
  --dir <path>    Target bin directory (default: ~/.local/bin)
  --uninstall     Remove installed binaries from the target directory
  -h, --help      Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --symlink)
      MODE="symlink"
      shift
      ;;
    --copy)
      MODE="copy"
      shift
      ;;
    --uninstall)
      MODE="uninstall"
      shift
      ;;
    --dir)
      if [[ $# -lt 2 || -z "${2:-}" ]]; then
        printf 'Error: --dir requires a non-empty path\n' >&2
        exit 1
      fi
      TARGET_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

TOOLS=("agy-statusline" "agy-title")

if [[ "$MODE" == "uninstall" ]]; then
  for tool in "${TOOLS[@]}"; do
    dest="${TARGET_DIR}/${tool}"
    if [[ -e "$dest" || -L "$dest" ]]; then
      rm -f "$dest"
      printf 'Removed %s\n' "$dest"
    else
      printf 'Not present: %s\n' "$dest"
    fi
  done
  exit 0
fi

if ! command -v jq >/dev/null 2>&1; then
  printf 'Warning: jq was not found in PATH. Both scripts require jq at runtime.\n' >&2
  printf 'Install it via Homebrew (brew install jq) or your OS package manager.\n' >&2
fi

mkdir -p "$TARGET_DIR"

for tool in "${TOOLS[@]}"; do
  src="${SCRIPT_DIR}/bin/${tool}"
  dest="${TARGET_DIR}/${tool}"
  if [[ ! -f "$src" ]]; then
    printf 'Error: missing source file %s\n' "$src" >&2
    exit 1
  fi
  chmod +x "$src"
  if [[ "$MODE" == "symlink" ]]; then
    ln -sfn "$src" "$dest"
    printf 'Linked %s -> %s\n' "$dest" "$src"
  else
    install -m 0755 "$src" "$dest"
    printf 'Installed %s\n' "$dest"
  fi
done

case ":${PATH}:" in
  *":${TARGET_DIR}:"*) ;;
  *)
    printf '\nNote: %s is not currently in your PATH.\n' "$TARGET_DIR"
    ;;
esac

cat <<EOF

Add the following to ~/.gemini/antigravity-cli/settings.json:

  "statusLine": {
    "type": "command",
    "command": "${TARGET_DIR}/agy-statusline",
    "enabled": true
  },
  "title": {
    "type": "command",
    "command": "${TARGET_DIR}/agy-title"
  }
EOF
