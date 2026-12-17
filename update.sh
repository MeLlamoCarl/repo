#!/bin/bash
# Rebuilds the APT index (Packages, Release) from the .deb files in debs/.
# Usage: ./update.sh, then commit and push. GitHub Pages serves this folder.
set -euo pipefail
cd "$(dirname "$0")"
BASE="https://mellamocarl.github.io/repo"

# Every depiction without its own banner gets its package banner if present, else the shared one.
for f in depictions/*/sileo.json; do
  pkg=$(basename "$(dirname "$f")")
  if [ -f "depictions/$pkg/banner.png" ]; then
    hdr="$BASE/depictions/$pkg/banner.png"
  else
    hdr="$BASE/assets/banner.png"
  fi
  sed -i "" "s|\"headerImage\": \"\"|\"headerImage\": \"$hdr\"|" "$f"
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
      if (system("test -f depictions/" pkg "/banner.png") == 0) {
        print "Header: " base "/depictions/" pkg "/banner.png"
      } else {
        print "Header: " base "/assets/banner.png"
      }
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

# Regenerates the package list in index.html between the PACKAGES markers.
python3 - <<'PY'
import html, os, re
def vkey(v):
    return [int(p) if p.isdigit() else p for p in re.split(r"[^0-9A-Za-z]+|(?<=\d)(?=\D)|(?<=\D)(?=\d)", v) if p]
pkgs = {}
for stanza in open("Packages", encoding="utf-8").read().split("\n\n"):
    f = {}
    for line in stanza.splitlines():
        m = re.match(r"^([A-Za-z0-9-]+):\s?(.*)$", line)
        if m and m.group(1) not in f:
            f[m.group(1)] = m.group(2).strip()
    p = f.get("Package")
    if not p:
        continue
    old = pkgs.get(p)
    try:
        newer = old is None or vkey(f.get("Version", "")) >= vkey(old.get("Version", ""))
    except TypeError:
        newer = True
    if newer:
        pkgs[p] = f
items = []
for p, f in sorted(pkgs.items(), key=lambda kv: (kv[1].get("Name", kv[0]).lower(), kv[0])):
    name = html.escape(f.get("Name", p))
    desc = html.escape(f.get("Description", ""))
    if os.path.isdir(f"depictions/{p}"):
        label = f'<a href="depictions/{html.escape(p)}/">{name}</a>'
    else:
        label = f"<strong>{name}</strong>"
    items.append(f"  <li>{label}: {desc}</li>" if desc else f"  <li>{label}</li>")
block = "<!-- PACKAGES:START -->\n<ul>\n" + "\n".join(items) + "\n</ul>\n<!-- PACKAGES:END -->"
src = open("index.html", encoding="utf-8").read()
out, n = re.subn(r"<!-- PACKAGES:START -->.*?<!-- PACKAGES:END -->", lambda _: block, src, flags=re.S)
if n != 1:
    raise SystemExit("index.html: PACKAGES markers not found")
if out != src:
    open("index.html", "w", encoding="utf-8").write(out)
PY

echo "Index updated: $(grep -c '^Package:' Packages) package(s)."
