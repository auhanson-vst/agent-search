#!/bin/bash
# agent-search uninstaller
#
# Removes the agent-search PATH block from shell rc files and deletes the
# installed wrapper scripts.
#
# Usage:
#   ./uninstall.sh [--prefix DIR]
#
# --prefix DIR   Install location to remove (default: $HOME/.agent-search)

set -euo pipefail

PREFIX="${AGENT_SEARCH_HOME:-$HOME/.agent-search}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --prefix)
      PREFIX="$2"
      shift 2
      ;;
    --prefix=*)
      PREFIX="${1#--prefix=}"
      shift
      ;;
    -h|--help)
      grep '^#' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "uninstall.sh: unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

MARKER_BEGIN="# >>> agent-search PATH guard >>>"
MARKER_END="# <<< agent-search PATH guard <<<"

remove_path_block() {
  local rc_file="$1"
  [[ -f "$rc_file" ]] || return 0

  if ! grep -qF "$MARKER_BEGIN" "$rc_file" 2>/dev/null; then
    return 0
  fi

  local tmp
  tmp="$(mktemp)"
  awk -v begin="$MARKER_BEGIN" -v end="$MARKER_END" '
    $0 == begin { skipping = 1; next }
    $0 == end   { skipping = 0; next }
    !skipping   { print }
  ' "$rc_file" > "$tmp"
  mv "$tmp" "$rc_file"
  echo "uninstall.sh: removed agent-search PATH block from $rc_file"
}

remove_path_block "$HOME/.zshrc"
remove_path_block "$HOME/.bashrc"
[[ -f "$HOME/.bash_profile" ]] && remove_path_block "$HOME/.bash_profile"

if [[ -d "$PREFIX" ]]; then
  rm -rf "$PREFIX"
  echo "uninstall.sh: removed $PREFIX"
else
  echo "uninstall.sh: $PREFIX not found, nothing to remove"
fi

echo ""
echo "Restart your shell (or 'source ~/.zshrc') to pick up the real find/grep/rg/fd again."
