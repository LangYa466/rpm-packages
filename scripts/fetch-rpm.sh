#!/usr/bin/env bash
# Download the upstream RPMs of a prebuilt package (packages/<name>.json .upstream) into out/<name>/.
set -euo pipefail
cd "$(dirname "$0")/.."

pkg=$1
rm -rf "out/$pkg"
mkdir -p "out/$pkg"
jq -r '.upstream[] | "\(.name)\t\(.url)\t\(.sha256)"' "packages/$pkg.json" | while IFS=$'\t' read -r name url sha256; do
  curl -fsSL --retry 3 -o "out/$pkg/$name" "$url"
  echo "$sha256  out/$pkg/$name" | sha256sum --check --quiet -
done
ls -l "out/$pkg"
