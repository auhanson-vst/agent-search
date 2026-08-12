#!/bin/bash
# search-guard.sh — shared guard sourced by the find/grep/rg/fd/etc wrapper
# scripts that live alongside this file.
#
# Purpose: block any search rooted at "/" (the filesystem root). Scanning the
# entire disk is never an appropriate action for an agent and is almost
# always a mistake (missing/empty path argument, wrong cwd, etc).
#
# A wrapper script looks like this:
#
#   #!/bin/bash
#   DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#   source "$DIR/search-guard.sh"
#   search_guard_run <mode> "$DIR" <real-tool-name> "$@"
#
# <mode> is one of:
#   path-first    — every non-flag argument is a candidate search path
#                   (e.g. `find`).
#   pattern-first — the FIRST non-flag argument is a search pattern, not a
#                   path; only subsequent non-flag args are candidate paths
#                   (e.g. `grep`, `rg`, `fd`, `ag`).
#
# The real binary is located at run time by searching $PATH with this
# script's own directory removed, so installing/uninstalling never requires
# renaming or hardcoding paths to the underlying tool.

_search_guard_is_root_path() {
  local arg="$1" resolved
  [[ "$arg" == "/" ]] && return 0
  if [[ -d "$arg" ]]; then
    resolved="$(cd "$arg" 2>/dev/null && pwd -P)"
    [[ "$resolved" == "/" ]] && return 0
  fi
  return 1
}

# Returns 0 (true) if the given mode+argv looks like it targets "/" as a
# search root, either explicitly or by defaulting to a "/" cwd.
_search_guard_check() {
  local mode="$1"
  shift
  local arg found_path=0 seen_positional=0 skip_first=0

  [[ "$mode" == "pattern-first" ]] && skip_first=1

  for arg in "$@"; do
    case "$arg" in
      -*) continue ;;   # skip flags/options
    esac
    if [[ "$skip_first" -eq 1 && "$seen_positional" -eq 0 ]]; then
      seen_positional=1
      continue   # this positional is the search pattern, not a path
    fi
    seen_positional=1
    found_path=1
    if _search_guard_is_root_path "$arg"; then
      return 0
    fi
  done

  # No explicit path-looking argument was given. Tools like `find`, `grep -r`,
  # `rg`, `fd` default to the current directory in that case — if the current
  # directory IS "/", that is equivalent to searching the whole disk.
  if [[ "$found_path" -eq 0 ]]; then
    local cwd
    cwd="$(pwd -P)"
    [[ "$cwd" == "/" ]] && return 0
  fi

  return 1
}

# Remove one directory entry from a ":"-separated PATH string.
_search_guard_strip_dir() {
  local path="$1" dir="$2" part joined=""
  local IFS=':'
  for part in $path; do
    [[ "$part" == "$dir" ]] && continue
    if [[ -z "$joined" ]]; then
      joined="$part"
    else
      joined="$joined:$part"
    fi
  done
  printf '%s' "$joined"
}

# search_guard_run <mode> <self-dir> <real-tool-name> [args...]
# Blocks with an error message if the search targets "/". Otherwise resolves
# the real tool binary (searching $PATH with <self-dir> removed so we never
# recurse into ourselves) and execs it with the original arguments.
search_guard_run() {
  local mode="$1" self_dir="$2" tool="$3"
  shift 3

  if _search_guard_check "$mode" "$@"; then
    echo "Agents aren't allowed to search /" >&2
    exit 1
  fi

  local filtered_path real_bin
  filtered_path="$(_search_guard_strip_dir "$PATH" "$self_dir")"
  real_bin="$(PATH="$filtered_path" command -v "$tool" 2>/dev/null)"

  if [[ -z "$real_bin" ]]; then
    echo "agent-search: could not find a real '$tool' binary on PATH (after excluding $self_dir)" >&2
    exit 127
  fi

  exec "$real_bin" "$@"
}
