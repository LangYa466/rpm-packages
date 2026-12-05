#!/usr/bin/env bash
# Upload out/<name>/*.rpm to the GitHub release <name>-<version>-<release> and pin them in the manifest.
set -euo pipefail
cd "$(dirname "$0")/.."

pkg=$1
: "${GITHUB_REPOSITORY:?set to owner/repo}"
manifest=packages/$pkg.json
upstream=$(jq -er .repo "$manifest")
utag=$(jq -er .tag "$manifest")
evr=${utag#v}-$(jq -er .release "$manifest")
tag=$pkg-$evr

shopt -s nullglob
rpms=("out/$pkg"/*.rpm)
(( ${#rpms[@]} )) || { echo "$pkg: no RPMs in out/$pkg" >&2; exit 1; }

if gh release view "$tag" --repo "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
  gh release upload "$tag" "${rpms[@]}" --clobber --repo "$GITHUB_REPOSITORY"
else
  gh release create "$tag" "${rpms[@]}" --repo "$GITHUB_REPOSITORY" --title "$pkg $evr" \
    --notes "Built from https://github.com/$upstream/tree/$utag"
fi

assets=$(for f in "${rpms[@]}"; do
  name=$(basename "$f")
  jq -n --arg name "$name" --arg sha256 "$(sha256sum "$f" | cut -d' ' -f1)" \
    --arg url "https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/$name" '{$name, $url, $sha256}'
done | jq -s .)
jq --argjson assets "$assets" '.assets = $assets' "$manifest" >"$manifest.tmp"
mv "$manifest.tmp" "$manifest"
