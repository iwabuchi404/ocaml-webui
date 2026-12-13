#!/usr/bin/env bash
# Check a Linux GUI probe log for backend failures that must fail a gate.
# EGL/Zink fallback warnings are reported as informational and do not fail.

set -u

if [ "$#" -lt 1 ]; then
  echo "usage: $0 LOGFILE [LOGFILE ...]" >&2
  exit 2
fi

critical_pattern='(-CRITICAL|CRITICAL[[:space:]]*\*\*|\bFATAL\b|Segmentation fault|Uncaught([[:space:]]|$))'
fallback_pattern='(EGL|Zink|zink|DRI3|Mesa|llvmpipe)'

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
  fallback_matches=$(grep -En "$fallback_pattern" "$log" 2>/dev/null || true)
  fallback_count=$(count_lines "$fallback_matches")

  if [ -n "$critical_matches" ]; then
    critical_count=$(count_lines "$critical_matches")
    echo "FAIL $log: $critical_count critical failure marker(s)"
    printf '%s\n' "$critical_matches" | sed 's/^/  /'
    status=1
  else
    echo "PASS $log: no critical failure markers"
  fi

  if [ "$fallback_count" -gt 0 ]; then
    echo "INFO $log: $fallback_count EGL/Zink fallback warning line(s) allowed"
  fi
done

exit "$status"
