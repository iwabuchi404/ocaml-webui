#!/usr/bin/env bash
# make-dist-archive.sh — build a distribution tarball from tracked files only.
#
# Unlike GitHub's auto-generated archive this materialises submodule content
# (vendor/webview is a build dependency). Untracked files (.git/, _opam/,
# _build/, node_modules/, local settings) are excluded by construction —
# only `git ls-files` output is archived.
#
# Pre-flight checks (aborts with reason):
#   1. uncommitted changes to tracked files  — archive must equal a commit
#   2. required webview submodule uninitialized or SHA mismatch
#   3. required files missing from the working tree
# Post-build: the actual tar listing is checked for the required entries;
# a failed listing leaves no distributable archive behind.
#
# Usage: tool/make-dist-archive.sh [output.tar.gz]
# Prints the archive path, its file list, and a SHA-256 manifest.

set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "make-dist-archive: ERROR: $*" >&2; exit 1; }

# --- pre-flight 1: tracked files must be clean -------------------------------
dirty="$(git status --porcelain -uno)"
[ -z "$dirty" ] || fail "uncommitted changes to tracked files:
$dirty"

# --- pre-flight 2: submodules initialized at the recorded SHA ----------------
sub_bad="$(git submodule status -- vendor/webview | awk '$1 ~ /^[-+]/')"
[ -z "$sub_bad" ] || fail "submodule not at the recorded commit (- = uninitialized, + = SHA mismatch):
$sub_bad"

# --- pre-flight 3: required source files present -----------------------------
required=(
  typed-webview.opam
  LICENSE
  vendor/webview/core/include/webview/webview.h
  vendor/webview/LICENSE
  vendor/webview2-sdk-1.0.1150.38/include/WebView2.h
  vendor/webview2-sdk-1.0.1150.38/LICENSE.txt
)
missing=()
for f in "${required[@]}"; do
  [ -f "$f" ] || missing+=("$f")
done
[ ${#missing[@]} -eq 0 ] || fail "required files missing: ${missing[*]}"

prefix="typed-webview-$(git describe --tags --always --dirty 2>/dev/null || git rev-parse --short HEAD)"
prefix="$(printf '%s' "$prefix" | tr -c 'A-Za-z0-9._-' '-')"
out="${1:-dist/${prefix}.tar.gz}"
[[ "$out" == *.tar.gz ]] || fail "output must end in .tar.gz"
prefix="${out##*/}"
prefix="${prefix%.tar.gz}"
case "$prefix" in
  ''|.|..|*\\*|*$'\n'*|*$'\r'*) fail "invalid archive directory name: $prefix" ;;
esac
# Escape replacement metacharacters in the literal directory name.
transform_prefix="$(printf '%s' "$prefix" | sed 's/[&|]/\\&/g')"
mkdir -p "$(dirname "$out")"

# Read committed bytes so a Windows checkout cannot ship CRLF shebangs.
stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
git -c core.autocrlf=false archive HEAD | tar -xf - -C "$stage"
git -C vendor/webview -c core.autocrlf=false archive HEAD | tar -xf - -C "$stage/vendor/webview"
git ls-files -z --recurse-submodules \
  | tar -C "$stage" --null --files-from=- \
        --transform "s|^|${transform_prefix}/|" \
        -czf "$out"

# --- post-build: inspect the actual tar listing ------------------------------
listing="$(tar -tzf "$out")"
while IFS= read -r entry; do
  [[ "$entry" == "$prefix/"* ]] || fail "archive contains paths outside top-level dir $prefix/"
done <<< "$listing"
post_missing=()
for f in "${required[@]}"; do
  grep -Fqx -- "${prefix}/${f}" <<< "$listing" \
    || post_missing+=("$f")
done
if [ ${#post_missing[@]} -gt 0 ]; then
  rm -f "$out"
  fail "archive missing required entries (removed $out): ${post_missing[*]}"
fi

sha256sum "$out" | tee "$out.sha256"
git ls-files -z --recurse-submodules | tr '\0' '\n' > "$out.files"
echo "archive: $out ($(wc -l < "$out.files") files)"
