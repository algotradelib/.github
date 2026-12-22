# Prints file:line for each line of a CHANGELOG.md that breaks the organization's form of Keep a Changelog 1.1.0, and
# exits 1 if any. The rules are listed in the repository's README.md.
# POSIX awk without `{n}` intervals, which some versions of mawk do not read.
function report(line, msg) {
  print FILENAME ":" line ": " msg
  found = 1
}

# Ends the open category: it needs something under it.
function end_category() {
  if (category != "" && !filled) {
    report(category_line, "nothing under ### " category)
  }
  category = ""
}

# Ends the open version: a released one needs something under it.
function end_version() {
  end_category()
  if (version != "" && version != "Unreleased" && !noted) {
    report(version_line, "nothing under [" version "]")
  }
}

function real_date(date,    part, days) {
  split(date, part, "-")
  split("31 28 31 30 31 30 31 31 30 31 30 31", days, " ")
  if (part[1] % 4 == 0 && (part[1] % 100 != 0 || part[1] % 400 == 0)) {
    days[2] = 29
  }
  return part[2] >= 1 && part[2] <= 12 && part[3] >= 1 && part[3] <= days[part[2] + 0]
}

# Whether version a is lower than version b.
function lower(a, b,    x, y, i) {
  split(a, x, ".")
  split(b, y, ".")
  for (i = 1; i <= 3; i++) {
    if (x[i] + 0 != y[i] + 0) {
      return x[i] + 0 < y[i] + 0
    }
  }
  return 0
}

BEGIN {
  number = "(0|[1-9][0-9]*)"
  release = "^## \\[" number "\\." number "\\." number "\\] - [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]( \\[YANKED\\])?$"
}

{
  sub(/\r$/, "")
}

NR == 1 && $0 != "# Changelog" {
  report(1, "the first line must be: # Changelog")
}

# A fence in a list item ends with the item, closed or not.
fence != "" && match($0, /^ *[^ \t]/) && RLENGTH <= margin {
  report(fence_line, "a code fence is not closed")
  fence = ""
}

# Fenced code is content, never a heading.
fence != "" {
  if (match($0, /^ ? ? ?(```+|~~~+)[ \t]*$/)) {
    mark = $0
    gsub(/[ \t]/, "", mark)
    if (substr(mark, 1, 1) == substr(fence, 1, 1) && length(mark) >= length(fence)) {
      fence = ""
    }
  }
  next
}

match($0, /^ ? ? ?(```+|~~~+)/) {
  fence = substr($0, 1, RLENGTH)
  margin = gsub(/ /, "", fence)
  fence_line = FNR
  filled = noted = 1
  next
}

/^ ? ? ?##([^#]|$)/ {
  end_version()
  versions++
  filled = noted = 0
  split("", seen)
  version_line = FNR
  if ($0 == "## [Unreleased]") {
    version = "Unreleased"
    if (versions > 1) {
      report(FNR, "[Unreleased] must come first, once")
    }
    next
  }
  if ($0 !~ release) {
    version = "?"
    noted = 1
    report(FNR, "a version must be: ## [Unreleased] or ## [X.Y.Z] - YYYY-MM-DD, with [YANKED] after a yanked one")
    next
  }
  version = $2
  gsub(/[][]/, "", version)
  if (!real_date($4)) {
    report(FNR, "no such date: " $4)
  }
  if (last != "" && !lower(version, last)) {
    report(FNR, "[" version "] must be lower than [" last "] above it")
  }
  last = version
  next
}

/^ ? ? ?###([^#]|$)/ {
  end_category()
  category = $2
  category_line = FNR
  filled = 0
  if (version == "") {
    report(FNR, "a category outside a version")
  }
  if ($0 !~ /^### (Added|Changed|Deprecated|Removed|Fixed|Security)$/) {
    report(FNR, "a category must be Added, Changed, Deprecated, Removed, Fixed or Security")
  } else if (category in seen) {
    report(FNR, "### " category " is already in this version")
  }
  seen[category] = 1
  next
}

/^ ? ? ?\[[^]]+\]:[ \t]*$/ {
  report(FNR, "a link definition must be on one line: [name]: url")
  next
}

# Neither a blank line nor a link definition is content.
/^[ \t]*$/ || /^ ? ? ?\[[^]]+\]:[ \t]*[^ \t]/ {
  next
}

{
  filled = noted = 1
}

END {
  if (NR == 0) {
    print FILENAME ":1: the file is empty"
    exit 1
  }
  if (fence != "") {
    report(fence_line, "a code fence is not closed")
  }
  end_version()
  exit found
}
