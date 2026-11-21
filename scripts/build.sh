#!/usr/bin/env bash
# Build signed dnf repodata in site/; package hrefs point at upstream GitHub release assets.
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf _work site
mkdir -p _work site

jq -r '.assets[] | "\(.url)\t\(.sha256)"' packages/*.json | while IFS=$'\t' read -r url sha256; do
  [[ $url == https://github.com/* ]] || { echo "Unsupported asset URL: $url" >&2; exit 1; }
  dest="_work/${url#https://github.com/}"
  mkdir -p "$(dirname "$dest")"
  curl -fsSL --retry 3 -o "$dest" "$url"
  echo "$sha256  $dest" | sha256sum --check --quiet -
done

createrepo_c --quiet --baseurl https://github.com/ --outputdir site _work
gpg --batch --yes --armor --detach-sign site/repodata/repomd.xml
cp RPM-GPG-KEY-langya466 langya466.repo site/
rm -rf _work
