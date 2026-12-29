#!/bin/sh
#
# Checks a repository's layout against its `.clang-format`; it only reads, and exits non-zero on any finding.
# Run from anywhere inside the repository; the format-check action runs it in the caller's checkout.
#
# 1. clang-format: every C++ file matches `.clang-format`.
# 2. Visual alignment: no code line indented more than 2 past the code line above it (`check-format.awk`).
#    clang-format accepts its own output, and its output aligns in a few shapes it cannot avoid
#    (`<<` under `<<`, a literal under a literal, a ternary hung from a `(`), so this is checked apart.
# 3. Padded trailing comments: no `//` or `#` after two or more spaces, in the C++, Markdown, atls, TOML, YAML, CMake
#    and shell files; `#` is not looked for in C++, nor in Markdown's Python code, where ruff wants two.
# 4. With FORMAT_TABS=true, no tab in the C++ files.
# 5. rustfmt: `cargo fmt --check` for every Cargo.toml, where the repository has one.
# 6. shfmt: every *.sh, with two spaces, indented case branches and a space after a redirection.
# 7. air: every R file, where the repository has an air.toml, whose `exclude` leaves files out.
# 8. The changelog's form, where the repository has a CHANGELOG.md at its root (`check-changelog.awk`).
#
# Use the clang-format the action installs (`pipx install clang-format==23.1.3`); another version may format
# differently. To fix a file: `clang-format -i <file>`, `cargo fmt`, `shfmt -i 2 -ci -sr -w <file>`, or `air format <file>`.
# Checks 1 and 2 are left out in a repository with no C++ files and no `.clang-format`.
#
# Environment, each a space-separated list of git pathspecs:
#   FORMAT_FILES     the C++ files (default: *.hpp *.cpp); extensionless headers by name or :(glob)include/<name>/*
#   FORMAT_EXCLUDE   paths to leave out (default: none)
#   FORMAT_MARKDOWN  the Markdown files (default: README*.md)
#   FORMAT_TABS      true adds check 4 (default: false)
#   CLANG_FORMAT     the clang-format to run (default: clang-format)
#
# Example, from a repository's root:
#   FORMAT_FILES='*.hpp *.cpp :(glob)include/<name>/*' path/to/.github/actions/format-check/check-format.sh

set -eu

here=$(cd "$(dirname "$0")" && pwd)
if ! top=$(git rev-parse --show-toplevel); then
  echo "check-format: run it inside a git checkout (in CI, after actions/checkout)" >&2
  exit 1
fi
cd "$top"
CLANG_FORMAT=${CLANG_FORMAT:-clang-format}
FORMAT_FILES=${FORMAT_FILES:-'*.hpp *.cpp'}
FORMAT_EXCLUDE=${FORMAT_EXCLUDE:-}
FORMAT_MARKDOWN=${FORMAT_MARKDOWN:-'README*.md'}
FORMAT_TABS=${FORMAT_TABS:-false}
failed=0

case "$FORMAT_TABS" in
  true | false) ;;
  *)
    echo "check-format: FORMAT_TABS must be true or false, not $FORMAT_TABS" >&2
    exit 1
    ;;
esac

# The lists are pathspecs for git, never globs for the shell.
set -f

excludes() {
  for path in $FORMAT_EXCLUDE; do
    printf ':(exclude)%s\n' "$path"
  done
}

# Listed once; a git error (a malformed pathspec) stops the run here instead of skipping a check.
# shellcheck disable=SC2046
cpp=$(git ls-files -- $FORMAT_FILES $(excludes))
# shellcheck disable=SC2046
markdown=$(git ls-files -- $FORMAT_MARKDOWN $(excludes))

if [ -z "$cpp" ] && [ -e .clang-format ]; then
  echo "check-format: FORMAT_FILES matches no file" >&2
  exit 1
fi

if [ -n "$cpp" ] && ! printf '%s\n' "$cpp" | xargs "$CLANG_FORMAT" --dry-run --Werror; then
  failed=1
fi

if [ -n "$cpp" ] && ! printf '%s\n' "$cpp" | xargs awk -f "$here/check-format.awk"; then
  failed=1
fi

# shellcheck disable=SC2046
others=$(git ls-files -- '*.atls' '*.toml' '*.yaml' '*.yml' '*.cmake' '*CMakeLists.txt' '*.sh' $(excludes))
if ! printf '%s\n' "$cpp" "$markdown" "$others" | grep -v '^$' | xargs awk -f "$here/check-comments.awk" /dev/null; then
  failed=1
fi

if [ "$FORMAT_TABS" = true ]; then
  tabs=$(printf '%s\n' "$cpp" | xargs grep -n "$(printf '\t')" /dev/null || true)
  if [ -n "$tabs" ]; then
    printf '%s\n' "$tabs" | sed 's/^\([^:]*:[0-9]*\):.*/\1: a tab/'
    failed=1
  fi
fi

manifests=$(git ls-files -- Cargo.toml '*/Cargo.toml')
for manifest in $manifests; do
  if ! cargo fmt --check --manifest-path "$manifest"; then
    failed=1
  fi
done

# shellcheck disable=SC2046
scripts=$(git ls-files -- '*.sh' $(excludes))
if [ -n "$scripts" ] && ! printf '%s\n' "$scripts" | xargs shfmt -i 2 -ci -sr -d; then
  failed=1
fi

if [ -n "$(git ls-files -- air.toml)" ] && ! air format . --check; then
  failed=1
fi

if [ -n "$(git ls-files -- CHANGELOG.md)" ] && ! awk -f "$here/check-changelog.awk" CHANGELOG.md; then
  failed=1
fi

exit "$failed"
