#!/usr/bin/env bash
# make-dist-archive.sh — build a distribution tarball from tracked files only.
#
# Unlike GitHub's auto-generated archive this materialises submodule content
# (vendor/webview is a build dependency). Untracked files (.git/, _opam/,
# _build/, node_modules/, local settings) are excluded by construction —
# only `git ls-files` output is archived.
#
# Usage: tool/make-dist-archive.sh [output.tar.gz]
# Prints the archive path, its file list, and a SHA-256 manifest.

set -euo pipefail
cd "$(dirname "$0")/.."

prefix="ocaml-webui-$(git describe --tags --always --dirty 2>/dev/null || git rev-parse --short HEAD)"
prefix="$(printf '%s' "$prefix" | tr -c 'A-Za-z0-9._-' '-')"
out="${1:-dist/${prefix}.tar.gz}"
mkdir -p "$(dirname "$out")"

git ls-files -z --recurse-submodules \
  | tar --null --files-from=- \
        --transform "s|^|${prefix}/|" \
        -czf "$out"

sha256sum "$out" | tee "$out.sha256"
git ls-files -z --recurse-submodules | tr '\0' '\n' > "$out.files"
echo "archive: $out ($(wc -l < "$out.files") files)"
