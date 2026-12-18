#!/usr/bin/env bash
# Sign out/<name>/*.rpm, upload them to the GitHub release <name>-<version>[-<release>]
# and pin them in the manifest. Needs the signing key in the gpg keyring.
set -euo pipefail
cd "$(dirname "$0")/.."

pkg=$1
: "${GITHUB_REPOSITORY:?set to owner/repo}"
manifest=packages/$pkg.json
upstream=$(jq -er .repo "$manifest")
utag=$(jq -er .tag "$manifest")
release=$(jq -r '.release // empty' "$manifest")
tag=$pkg-${utag#v}${release:+-$release}

shopt -s nullglob
rpms=("out/$pkg"/*.rpm)
(( ${#rpms[@]} )) || { echo "$pkg: no RPMs in out/$pkg" >&2; exit 1; }

fpr=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "fpr" { print $10; exit }')
[[ -n $fpr ]] || { echo "no signing key in the gpg keyring" >&2; exit 1; }
rpmsign --addsign --define "_openpgp_sign_id $fpr" "${rpms[@]}"
# Fail before upload unless every RPM verifies against the published key alone.
db=$(mktemp -d)
rpmkeys --dbpath "$db" --import RPM-GPG-KEY-langya466
# Older rpm exits 0 for unsigned packages, printing only "digests OK"; the grep decides.
checks=$(rpmkeys --dbpath "$db" --checksig "${rpms[@]}" 2>&1) || true
rm -rf "$db"
echo "$checks"
if grep -v ': digests signatures OK$' <<<"$checks"; then
  echo "$pkg: RPMs above are not signed by RPM-GPG-KEY-langya466" >&2
  exit 1
fi

if [[ -f packages/$pkg.spec ]]; then
  notes="Built from https://github.com/$upstream/tree/$utag"
else
  notes="Signed copies of https://github.com/$upstream/releases/tag/$utag"
fi
if gh release view "$tag" --repo "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
  gh release upload "$tag" "${rpms[@]}" --clobber --repo "$GITHUB_REPOSITORY"
else
  gh release create "$tag" "${rpms[@]}" --repo "$GITHUB_REPOSITORY" --title "$pkg ${tag#"$pkg"-}" --notes "$notes"
fi

assets=$(for f in "${rpms[@]}"; do
  name=$(basename "$f")
  jq -n --arg name "$name" --arg sha256 "$(sha256sum "$f" | cut -d' ' -f1)" \
    --arg url "https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/$name" '{$name, $url, $sha256}'
done | jq -s .)
jq --argjson assets "$assets" '.assets = $assets' "$manifest" >"$manifest.tmp"
mv "$manifest.tmp" "$manifest"
