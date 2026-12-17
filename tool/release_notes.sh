#!/usr/bin/env bash
# Prints the CHANGELOG.md section for a version, without its heading.
#   tool/release_notes.sh 1.0.0
set -euo pipefail
version="${1:?usage: release_notes.sh <version>}"
cd "$(dirname "$0")/.."
awk -v v="$version" '
  $0 ~ "^## \\[" v "\\]" { on = 1; next }
  on && /^## \[/ { exit }
  on && /^\[[^]]+\]: / { next }
  on { print }
' CHANGELOG.md | sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;ba' -e '}'
