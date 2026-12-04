#!/bin/bash
# Rebuilds the APT index (Packages, Release) from the .deb files in debs/.
# Usage: ./update.sh, then commit and push. GitHub Pages serves this folder.
set -euo pipefail
cd "$(dirname "$0")"
BASE="https://mellamocarl.github.io/repo"

# Every depiction without its own banner gets the shared one.
for f in depictions/*/sileo.json; do
  sed -i "" "s|\"headerImage\": \"\"|\"headerImage\": \"$BASE/assets/banner.png\"|" "$f"
done

dpkg-scanpackages --multiversion debs /dev/null 2>/dev/null > Packages.raw

# Adds the depiction, icon and homepage fields for packages that have a folder in depictions/.
awk -v base="$BASE" '
  /^Package: / { pkg = $2 }
  /^$/ {
    if (pkg != "" && system("test -d depictions/" pkg) == 0) {
      print "Depiction: " base "/depictions/" pkg "/"
      print "SileoDepiction: " base "/depictions/" pkg "/sileo.json"
      print "Icon: " base "/depictions/" pkg "/icon.png"
      print "Header: " base "/assets/banner.png"
    }
    pkg = ""
  }
  { print }
' Packages.raw > Packages
rm Packages.raw

gzip -9 -k -f Packages
bzip2 -9 -k -f Packages
xz -9 -k -f Packages
zstd -q -19 -f Packages -o Packages.zst

{
  cat <<HEAD
Origin: MeLlamoCarl
Label: MeLlamoCarl
Suite: stable
Version: 1.0
Codename: ios
Architectures: iphoneos-arm64 iphoneos-arm
Components: main
Description: Tweaks by MeLlamoCarl
HEAD
  for algo in MD5Sum:md5 SHA256:sha256; do
    echo "${algo%%:*}:"
    for f in Packages Packages.gz Packages.bz2 Packages.xz Packages.zst; do
      sum=$(openssl dgst -"${algo##*:}" -r "$f" | cut -d' ' -f1)
      echo " $sum $(stat -f%z "$f") $f"
    done
  done
} > Release

echo "Index updated: $(grep -c '^Package:' Packages) package(s)."
