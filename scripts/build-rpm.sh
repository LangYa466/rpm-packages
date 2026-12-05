#!/usr/bin/env bash
# Build binary RPMs of a source package (packages/<name>.spec) into out/<name>/.
# Run as root inside the Fedora release the RPMs target.
set -euo pipefail
cd "$(dirname "$0")/.."

pkg=$1
spec=packages/$pkg.spec
manifest=packages/$pkg.json
tag=$(jq -er .tag "$manifest")
defs=(--define "pkg_version ${tag#v}" --define "pkg_release $(jq -er .release "$manifest")")
top=$PWD/_rpm/$pkg

rm -rf "$top" "out/$pkg"
mkdir -p "$top/SOURCES" "out/$pkg"
spectool "${defs[@]}" --get-files --directory "$top/SOURCES" "$spec"
dnf -y -q builddep "${defs[@]}" "$spec"

# Zig projects build with the exact upstream toolchain release they pin.
source0=$top/SOURCES/$(spectool "${defs[@]}" --list-files --source 0 "$spec" | sed 's|.*/||')
if zon=$(tar -xzOf "$source0" --wildcards --no-wildcards-match-slash '*/build.zig.zon' 2>/dev/null); then
  zig_version=$(sed -n 's/.*\.minimum_zig_version = "\(.*\)".*/\1/p' <<<"$zon")
  read -r url sha256 < <(curl -fsSL --retry 3 https://ziglang.org/download/index.json |
    jq -er --arg v "$zig_version" --arg t "$(uname -m)-linux" '.[$v][$t] | "\(.tarball) \(.shasum)"')
  curl -fsSL --retry 3 -o "$top/zig.tar.xz" "$url"
  echo "$sha256  $top/zig.tar.xz" | sha256sum --check --quiet -
  mkdir "$top/zig"
  tar -xJf "$top/zig.tar.xz" -C "$top/zig" --strip-components=1
  export PATH=$top/zig:$PATH
fi

rpmbuild -bb "${defs[@]}" --define "_topdir $top" "$spec"
cp "$top"/RPMS/*/*.rpm "out/$pkg/"
ls -l "out/$pkg"
