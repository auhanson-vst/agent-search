#!/bin/bash
# agent-search installer
#
# Installs guarded wrapper scripts for find/grep/egrep/fgrep/rg/fd/ag ahead
# of the real tools on $PATH. Any of those commands invoked by an agent (or
# anyone else) that would search from the filesystem root "/" fail closed
# with "Agents aren't allowed to search /" instead of running.
#
# Usage:
#   ./install.sh [--prefix DIR]
#
# --prefix DIR   Install location (default: $HOME/.agent-search)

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
      echo "install.sh: unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_BIN="$SCRIPT_DIR/bin"
DEST_BIN="$PREFIX/bin"

if [[ ! -d "$SRC_BIN" ]]; then
  echo "install.sh: expected wrapper scripts at $SRC_BIN — run this from the agent-search repo" >&2
  exit 1
fi

mkdir -p "$DEST_BIN"
cp -f "$SRC_BIN"/* "$DEST_BIN/"
chmod +x "$DEST_BIN"/*

MARKER_BEGIN="# >>> agent-search PATH guard >>>"
MARKER_END="# <<< agent-search PATH guard <<<"
PATH_LINE="export PATH=\"$DEST_BIN:\$PATH\""

add_path_block() {
  local rc_file="$1"
  [[ -f "$rc_file" ]] || return 0

  if grep -qF "$MARKER_BEGIN" "$rc_file" 2>/dev/null; then
    echo "install.sh: $rc_file already has an agent-search PATH block, leaving as-is"
    return 0
  fi

  {
    echo ""
    echo "$MARKER_BEGIN"
    echo "# Routes find/grep/egrep/fgrep/rg/fd/ag through agent-search guards."
    echo "# Managed by agent-search install.sh — remove with uninstall.sh."
    echo "$PATH_LINE"
    echo "$MARKER_END"
  } >> "$rc_file"
  echo "install.sh: added PATH entry to $rc_file"
}

touch "$HOME/.zshrc" "$HOME/.bashrc"
add_path_block "$HOME/.zshrc"
add_path_block "$HOME/.bashrc"
[[ -f "$HOME/.bash_profile" ]] && add_path_block "$HOME/.bash_profile"

echo ""
echo "agent-search installed to: $DEST_BIN"
echo "Wrapped tools: $(cd "$DEST_BIN" && ls | grep -v '\.sh$' | tr '\n' ' ')"
echo ""
echo "Restart your shell (or 'source ~/.zshrc') so $DEST_BIN is first on PATH."
echo "Verify with:  find / -maxdepth 1   -> should print: Agents aren't allowed to search /"
