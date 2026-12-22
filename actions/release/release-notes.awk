# Prints one version's part of a CHANGELOG.md, without its heading, then the file's one-line link definitions
# (`[name]: url`), which GitHub does not show but the notes' links need:
#
#   awk -v version=0.1.0 -f release-notes.awk CHANGELOG.md
#
# Prints nothing and exits 1 when the file has no such version, has it twice, has nothing under it, or has a link
# definition with its URL on the next line.
# A heading in fenced code is text. POSIX awk without `{n}` intervals, which some versions of mawk do not read.
function fail(msg) {
  print "release: " msg | "cat 1>&2"
  close("cat 1>&2")
  exit 1
}

{
  sub(/\r$/, "")
  text = 1
}

# A fence in a list item ends with the item, closed or not.
fence != "" && match($0, /^ *[^ \t]/) && RLENGTH <= margin {
  unclosed = 1
  fence = ""
}

fence != "" {
  if (match($0, /^ ? ? ?(```+|~~~+)[ \t]*$/)) {
    mark = $0
    gsub(/[ \t]/, "", mark)
    if (substr(mark, 1, 1) == substr(fence, 1, 1) && length(mark) >= length(fence)) {
      fence = ""
    }
  }
  text = 0
}

text && match($0, /^ ? ? ?(```+|~~~+)/) {
  fence = substr($0, 1, RLENGTH)
  margin = gsub(/ /, "", fence)
  text = 0
}

text && /^ ? ? ?##([^#]|$)/ {
  inside = index($0, "## [" version "] - ") == 1
  matches += inside
  next
}

text && /^ ? ? ?\[[^]]+\]:[ \t]*$/ {
  wrapped = FNR
  next
}

text && /^ ? ? ?\[[^]]+\]:[ \t]*[^ \t]/ {
  links = links $0 "\n"
  next
}

inside {
  if (!text || $0 !~ /^([ \t]*| ? ? ?###([^#].*)?)$/) {
    noted = 1
  }
  if (notes != "" || $0 !~ /^[ \t]*$/) {
    notes = notes $0 "\n"
  }
}

END {
  if (matches == 0) {
    fail("CHANGELOG.md has no version [" version "]")
  }
  if (matches > 1) {
    fail("CHANGELOG.md has [" version "] " matches " times")
  }
  if (!noted) {
    fail("CHANGELOG.md has nothing under [" version "]")
  }
  if (unclosed || fence != "") {
    fail("CHANGELOG.md has a code fence that is not closed")
  }
  if (wrapped) {
    fail("CHANGELOG.md:" wrapped ": a link definition must be on one line")
  }
  sub(/\n+$/, "\n", notes)
  printf "%s", notes
  if (links != "") {
    printf "\n%s", links
  }
}
