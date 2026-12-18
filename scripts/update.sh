#!/usr/bin/env bash
# Pin each package manifest to its latest upstream release; prints updated package names.
# Prebuilt packages record the upstream GitHub release assets in .upstream; source
# packages (those with packages/<name>.spec) track the newest vX.Y.Z tag. Both clear
# .assets so the workflow fetches or rebuilds, signs and republishes them.
set -euo pipefail
cd "$(dirname "$0")/.."

api() {
  curl -fsSL --retry 3 -H 'Accept: application/vnd.github+json' \
    ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/$1"
}

for manifest in packages/*.json; do
  pkg=$(basename "$manifest" .json)
  repo=$(jq -er .repo "$manifest")
  current=$(jq -r .tag "$manifest")
  spec=packages/$pkg.spec

  if [[ -f $spec ]]; then
    tag=$(git ls-remote --tags --refs "https://github.com/$repo.git" | sed 's|.*refs/tags/||' |
      grep -E '^v?[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
    [[ -n $tag ]] || { echo "$pkg: no version tags in $repo" >&2; exit 1; }
  else
    release=$(api "repos/$repo/releases/latest")
    tag=$(jq -er .tag_name <<<"$release")
    [[ $tag =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "$pkg: unexpected tag $tag" >&2; exit 1; }
  fi
  if [[ $tag == "$current" ]]; then
    echo "$pkg: up to date ($tag)" >&2
    continue
  fi

  if [[ -f $spec ]]; then
    # Tags can land before the release tarball does; retry on the next run.
    source0=$(spectool --define "pkg_version ${tag#v}" --define "pkg_release 1" \
      --list-files --source 0 "$spec" | sed 's/^Source0: *//')
    if ! curl -fsSIL --retry 3 -o /dev/null "$source0"; then
      echo "$pkg: $tag source not published yet ($source0)" >&2
      continue
    fi
    jq --arg tag "$tag" '.tag = $tag | .release = 1 | .assets = []' "$manifest" >"$manifest.tmp"
  else
    regex=$(jq -er .asset_regex "$manifest")
    assets=$(jq --arg re "$regex" '[.assets[] | select(.name | test($re))
      | {name, url: .browser_download_url, sha256: (.digest // "" | ltrimstr("sha256:"))}]' <<<"$release")
    if jq -e 'length == 0 or any(.sha256 | test("^[0-9a-f]{64}$") | not)' <<<"$assets" >/dev/null; then
      echo "$pkg: $tag has no matching assets with sha256 digests" >&2
      exit 1
    fi
    jq --arg tag "$tag" --argjson assets "$assets" '.tag = $tag | .upstream = $assets | .assets = []' "$manifest" >"$manifest.tmp"
  fi

  mv "$manifest.tmp" "$manifest"
  echo "$pkg: ${current:-none} -> $tag" >&2
  echo "$pkg ${tag#v}"
done
