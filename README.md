# MeLlamoCarl's Repo

APT repository for jailbreak tweaks by MeLlamoCarl, served with GitHub Pages.

Add it to Sileo, Zebra or Cydia: `https://mellamocarl.github.io/repo/`

## Publishing a package

1. Copy the `.deb` into `debs/` (built with `make package FINALPACKAGE=1`).
2. Optionally add `depictions/<package id>/` with `index.html`, `sileo.json` and `icon.png`.
3. Run `./update.sh` to rebuild `Packages` and `Release`, then commit and push.
