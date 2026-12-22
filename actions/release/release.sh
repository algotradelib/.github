#!/bin/sh
#
# Releases the tag in REF (refs/tags/v<major>.<minor>.<patch>) with its part of ./CHANGELOG.md, for the release action.
# The release is named <repository> <version>. Environment: REF, and gh's GH_REPO (<owner>/<repository>) and GH_TOKEN.

set -eu

here=$(cd "$(dirname "$0")" && pwd)
if ! printf '%s\n' "$REF" | grep -qxE 'refs/tags/v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'; then
    echo "::error::release: $REF is not a tag v<major>.<minor>.<patch>"
    exit 1
fi
tag=${REF#refs/tags/}
if [ ! -f CHANGELOG.md ]; then
    echo "::error::release: no CHANGELOG.md (run it after actions/checkout)"
    exit 1
fi

notes=$(mktemp)
trap 'rm -f "$notes"' EXIT
if ! awk -v version="${tag#v}" -f "$here/release-notes.awk" CHANGELOG.md > "$notes"; then
    echo "::error::release: no notes for $tag in CHANGELOG.md"
    exit 1
fi
gh release create "$tag" --verify-tag --title "${GH_REPO##*/} ${tag#v}" --notes-file "$notes"
