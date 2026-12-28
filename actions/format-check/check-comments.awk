# Reports each trailing comment that follows two or more spaces, and exits non-zero on any (check-format.sh, check 3).
# A line that is a comment as a whole is skipped: commented-out code keeps its own indentation.

FNR == 1 {
  python = 0
  hash = FILENAME ~ /\.(md|atls|toml|yaml|yml|cmake|sh)$/ || FILENAME ~ /CMakeLists\.txt$/
}

/^ *```/ {
  python = !python && /python/
}

/^ *\/\// || (hash && /^ *#/) {
  next
}

/[^ ]  +\/\// || (hash && !python && /[^ |]  +#( |$)/) {
  print FILENAME ":" FNR ": a trailing comment after more than one space"
  failed = 1
}

END {
  exit failed
}
