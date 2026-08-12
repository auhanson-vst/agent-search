# agent-search

Guarded wrapper scripts for `find`, `grep`, `egrep`, `fgrep`, `rg`, `fd`, and
`ag` that refuse to search the filesystem root `/`.

Agents (and humans) occasionally run a search with a missing/empty path
argument, or from the wrong current directory, and end up scanning the
entire disk. `agent-search` puts guarded wrappers ahead of the real tools on
`$PATH` so any of those commands fail closed instead:

```
$ find / -maxdepth 1
Agents aren't allowed to search /
$ (cd / && rg foo)
Agents aren't allowed to search /
```

Normal, scoped searches are unaffected:

```
$ find . -name "*.md"
$ rg "TODO" src/
$ grep -r "pattern" ./some/dir
```

## How it works

Each wrapper (`bin/find`, `bin/grep`, `bin/rg`, `bin/fd`, ...) is a tiny shell
script that sources `bin/search-guard.sh` and calls `search_guard_run`:

1. It inspects the arguments (and, for pattern-based tools, skips the first
   positional argument since that's the search pattern, not a path) looking
   for a path that is exactly `/` or resolves to `/`.
2. If no path argument was given at all, it falls back to checking whether
   the current working directory is `/`.
3. If either check matches, it prints `Agents aren't allowed to search /` to
   stderr and exits `1` — the real tool never runs.
4. Otherwise it resolves the real binary by searching `$PATH` with the
   wrapper's own directory removed (so it can never call itself), and
   `exec`s it with the original arguments untouched.

No binaries are renamed and nothing is hardcoded — installing/uninstalling
just adds/removes a directory from `$PATH`.

## Install

```
git clone git@github.com:auhanson-vst/agent-search.git
cd agent-search
./install.sh
```

This copies the wrapper scripts to `~/.agent-search/bin` and adds a marked
block to `~/.zshrc`, `~/.bashrc`, and `~/.bash_profile` (if present) that
prepends that directory to `$PATH`. Restart your shell (or `source
~/.zshrc`) afterward.

Custom install location:

```
./install.sh --prefix /path/to/somewhere
```

## Uninstall

```
./uninstall.sh
```

Removes the managed `$PATH` block from your shell rc files and deletes the
installed directory (`~/.agent-search` by default, or `--prefix DIR` /
`AGENT_SEARCH_HOME` if customized).

## Supported tools

`find`, `grep`, `egrep`, `fgrep`, `rg` (ripgrep), `fd`, `ag` (the silver
searcher) — guarding whichever of these are actually present on your system;
missing tools simply print a "not found" error like normal.
