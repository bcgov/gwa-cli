#!/usr/bin/env bash
# Picks the release version for the commit in GITHUB_SHA and writes it to
# GITHUB_OUTPUT:
#   version=vX.Y.Z   the version to release, or empty to skip the release
#   new_tag=true     when the tag still has to be created and pushed
#
# The bump starts from the highest vX.Y.Z tag, not the latest GitHub release.
# Pre-releases are never "latest", and a deleted release can leave its tag.
# The merged PR's label picks the bump: release:major, release:minor, or a
# patch by default. The norelease label skips the release.
set -euo pipefail

semver='^v[0-9]+\.[0-9]+\.[0-9]+$'

# A re-run of the same commit reuses its tag instead of using up a new number
existing=$(git tag --points-at "$GITHUB_SHA" --list 'v*' | grep -E "$semver" | sort -V | tail -n1 || true)
if [[ -n "$existing" ]]; then
  echo "$GITHUB_SHA is already tagged $existing, reusing it"
  { echo "version=$existing"; echo "new_tag=false"; } >> "$GITHUB_OUTPUT"
  exit 0
fi

labels=$(gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_SHA/pulls" --jq '.[0].labels // [] | .[].name')

if grep -qx 'norelease' <<<"$labels"; then
  echo "The merged PR has the norelease label, skipping the release"
  { echo "version="; echo "new_tag=false"; } >> "$GITHUB_OUTPUT"
  exit 0
fi

latest=$(git tag --list 'v*' | grep -E "$semver" | sort -V | tail -n1 || true)
latest=${latest:-v0.0.0}
IFS=. read -r major minor patch <<<"${latest#v}"

if grep -qx 'release:major' <<<"$labels"; then
  major=$((major + 1)); minor=0; patch=0
elif grep -qx 'release:minor' <<<"$labels"; then
  minor=$((minor + 1)); patch=0
else
  patch=$((patch + 1))
fi

version="v$major.$minor.$patch"
echo "Highest tag is $latest, releasing $version"
{ echo "version=$version"; echo "new_tag=true"; } >> "$GITHUB_OUTPUT"
