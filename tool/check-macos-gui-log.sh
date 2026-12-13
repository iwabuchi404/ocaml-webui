#!/usr/bin/env bash
# Check a macOS GUI probe log for backend failures that must fail a gate.

set -u

if [ "$#" -lt 1 ]; then
  echo "usage: $0 LOGFILE [LOGFILE ...]" >&2
  exit 2
fi

critical_pattern='(-CRITICAL|CRITICAL[[:space:]]*\*\*|\bFATAL\b|Segmentation fault|Uncaught([[:space:]]|$)|Terminating app due to uncaught exception|NSInternalInconsistencyException|Assertion failure|EXC_BAD_ACCESS)'

count_lines() {
  if [ -z "$1" ]; then
    printf '0\n'
  else
    printf '%s\n' "$1" | wc -l
  fi
}

status=0
for log in "$@"; do
  if [ ! -f "$log" ]; then
    echo "FAIL $log: file does not exist"
    status=1
    continue
  fi

  critical_matches=$(grep -Eni "$critical_pattern" "$log" 2>/dev/null || true)

  if [ -n "$critical_matches" ]; then
    critical_count=$(count_lines "$critical_matches")
    echo "FAIL $log: $critical_count critical failure marker(s)"
    printf '%s\n' "$critical_matches" | sed 's/^/  /'
    status=1
  else
    echo "PASS $log: no critical failure markers"
  fi
done

exit "$status"
