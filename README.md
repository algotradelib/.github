# algotradelib/.github

The organization's profile (`profile/README.md`) and the CI steps its repositories share.

## Actions

Use them as `algotradelib/.github/actions/<name>@main`; a change here changes every repository's CI at once.

| Action | What it does |
| --- | --- |
| `setup-atl` | Downloads the installed algotradelib, adds it to `CMAKE_PREFIX_PATH`, and installs Boost and OpenSSL with the system's package manager; output `path`. |
| `setup-atlc` | Downloads atlc for the runner and puts it on `PATH`; outputs `path` and `atlc`. |
| `setup-atlbroker` | Downloads atlbroker for the runner and puts it on `PATH`; outputs `path` and `atlbroker`. |
| `format-check` | Checks C++ files against the repository's `.clang-format`, with no visual alignment, that no trailing comment is padded there or in Markdown, atls, TOML, YAML, CMake and shell files, Rust with `cargo fmt --check` where there is a `Cargo.toml`, shell scripts with `shfmt`, R files with `air` where there is an `air.toml`, and `CHANGELOG.md` where there is one (below); inputs `files`, `exclude`, `markdown`, `tabs`. |
| `release` | Releases the pushed tag `v<major>.<minor>.<patch>` on GitHub as `<repository> <version>` (`cmdatl 0.1.0`), with that version's part of `CHANGELOG.md` as the notes. |
| `update-tap` | Points the repository's formula in `algotradelib/homebrew-atls` at the commit just pushed to `main` (its `revision:` and a higher `version`), and pushes the tap; inputs `formula`, `token` (one that can push to the tap), `commit` and `committed-at` (the pushed head commit by default; from a `workflow_run` after CI, the tested one). |
| `update-skills` | Copies the named skills from the repository's checkout into its plugin in `algotradelib/skills` (which then holds exactly those) and pushes it; inputs `skills` (folder names in `skills/`, one per line) and `token` (one that can push to `algotradelib/skills`). |

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: algotradelib/.github/actions/setup-atl@main
  - id: atlc
    uses: algotradelib/.github/actions/setup-atlc@main
  - run: cmake -S . -B build && cmake --build build
```

```yaml
- uses: algotradelib/.github/actions/format-check@main
  with:
    files: "*.hpp *.cpp :(glob)include/mylib/*"
    markdown: "README*.md docs/*.md"
```

`actions/format-check/check-format.sh` runs the same check locally, from a repository's root, with that repository's lists:
`FORMAT_FILES='*.hpp *.cpp' FORMAT_MARKDOWN='README*.md' path/to/.github/actions/format-check/check-format.sh`.

## Changelog and release

`format-check` holds a `CHANGELOG.md` to this form of [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/):

- The first line is `# Changelog`.
- A version is `## [X.Y.Z] - YYYY-MM-DD`, with ` [YANKED]` after a yanked one; no pre-release version, no inline link.
- The highest version comes first; `## [Unreleased]`, if there is one, comes before them all.
- A category is `### Added`, `Changed`, `Deprecated`, `Removed`, `Fixed` or `Security`, once in a version and never empty.
- A released version has something under it.
- A link definition is on one line: `[name]: url`.

`release` then needs one workflow, `.github/workflows/release.yaml`:

```yaml
name: release

on:
  push:
    tags: ['v[0-9]+.[0-9]+.[0-9]+']

permissions:
  contents: write

jobs:
  release:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: algotradelib/.github/actions/release@main
```

The release starts no `on: release` workflow; a workflow that follows a release takes the same tag trigger.
