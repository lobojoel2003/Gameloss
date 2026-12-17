#!/usr/bin/env bash
# Bumps the app version, moves the changelog's Unreleased notes under the new
# version, commits and tags it. Push with `git push --follow-tags` to release.
#
#   tool/bump_version.sh patch|minor|major [--no-commit]
#
# The version name (X.Y.Z) and the build number (+N) both live in
# pubspec.yaml. The build number goes up by one on every release so Android
# and iOS always accept the update.
set -euo pipefail
part="${1:?usage: bump_version.sh patch|minor|major [--no-commit]}"
commit=true
[ "${2:-}" = "--no-commit" ] && commit=false
cd "$(dirname "$0")/.."

raw=$(grep -E '^version:' pubspec.yaml | sed -E 's/version: *//')
name="${raw%%+*}"
build="${raw##*+}"
IFS=. read -r major minor patch <<< "${name%%-*}"
case "$part" in
  major) major=$((major + 1)); minor=0; patch=0 ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  patch) patch=$((patch + 1)) ;;
  *) echo "unknown part: $part" >&2; exit 2 ;;
esac
next="${major}.${minor}.${patch}"
next_build=$((build + 1))
today=$(date +%Y-%m-%d)

if ! grep -q '^## \[Unreleased\]' CHANGELOG.md; then
  echo "CHANGELOG.md has no '## [Unreleased]' section" >&2
  exit 1
fi

sed -i.bak -E "s/^version: .*/version: ${next}+${next_build}/" pubspec.yaml
sed -i.bak -E "s/^## \[Unreleased\]/## [Unreleased]\n\n## [${next}] - ${today}/" CHANGELOG.md
repo="https://github.com/lobojoel2003/Gameloss"
sed -i.bak -E "s#^\[Unreleased\]: .*#[Unreleased]: ${repo}/compare/v${next}...HEAD\n[${next}]: ${repo}/compare/v${name}...v${next}#" CHANGELOG.md
rm -f pubspec.yaml.bak CHANGELOG.md.bak

echo "Version ${name}+${build} -> ${next}+${next_build}"
if $commit; then
  git add pubspec.yaml CHANGELOG.md
  git commit -m "Release ${next}"
  git tag -a "v${next}" -m "Gameloss ${next}"
  echo "Tagged v${next}. Push with: git push --follow-tags"
fi
