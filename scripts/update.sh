#!/usr/bin/env bash
# Pin each package manifest to its latest upstream release; prints updated package names.
set -euo pipefail
cd "$(dirname "$0")/.."

api() {
  curl -fsSL --retry 3 -H 'Accept: application/vnd.github+json' \
    ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/$1"
}

for manifest in packages/*.json; do
  pkg=$(basename "$manifest" .json)
  repo=$(jq -er .repo "$manifest")
  regex=$(jq -er .asset_regex "$manifest")
  current=$(jq -r .tag "$manifest")

  release=$(api "repos/$repo/releases/latest")
  tag=$(jq -er .tag_name <<<"$release")
  [[ $tag =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "$pkg: unexpected tag $tag" >&2; exit 1; }
  if [[ $tag == "$current" ]]; then
    echo "$pkg: up to date ($tag)" >&2
    continue
  fi

  assets=$(jq --arg re "$regex" '[.assets[] | select(.name | test($re))
    | {name, url: .browser_download_url, sha256: (.digest // "" | ltrimstr("sha256:"))}]' <<<"$release")
  if jq -e 'length == 0 or any(.sha256 | test("^[0-9a-f]{64}$") | not)' <<<"$assets" >/dev/null; then
    echo "$pkg: $tag has no matching assets with sha256 digests" >&2
    exit 1
  fi

  jq --arg tag "$tag" --argjson assets "$assets" '.tag = $tag | .assets = $assets' "$manifest" >"$manifest.tmp"
  mv "$manifest.tmp" "$manifest"
  echo "$pkg: ${current:-none} -> $tag" >&2
  echo "$pkg ${tag#v}"
done
