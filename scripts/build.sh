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
rows=$(jq -r '(input_filename | split("/")[-1] | rtrimstr(".json")) as $pkg
  | @html "      <tr><td>\($pkg)</td><td>\(.tag | ltrimstr("v"))</td><td><a href=\"https://github.com/\(.repo)\">\(.repo)</a></td></tr>"' packages/*.json)
template=$(<index.html)
# Quoted replacement: bash 5.2 otherwise expands "&" in it to the match.
printf '%s\n' "${template/@PACKAGES@/"$rows"}" >site/index.html
rm -rf _work
