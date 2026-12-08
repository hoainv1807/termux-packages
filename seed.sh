#!/usr/bin/env bash
# Runs INSIDE the builder container (cwd = termux-packages root).
# Installs already-published .debs whose version is still current into the
# prefix and writes the built-package markers, so build-package.sh skips them
# and only rebuilds what changed.
# Usage: seed.sh <dir with .debs> <manifest.txt>
set -euo pipefail
here=$(dirname "$(realpath "$0")")
debdir="$1"; manifest="$2"
. "$here/lib.sh"

declare -A want=()
while IFS='=' read -r n v; do [ -n "$n" ] && want[$n]="$v"; done < "$manifest"

markers=/data/data/.built-packages
mkdir -p "$markers"
seeded=0; stale=0
shopt -s nullglob
for deb in "$debdir"/*.deb; do
	pkg=$(dpkg-deb -f "$deb" Package)
	ver=$(dpkg-deb -f "$deb" Version)
	parent_dir=$(cm_pkg_dir "$pkg") || { stale=$((stale+1)); continue; }
	parent=${parent_dir##*/}
	if [ "${want[$parent]:-}" != "$ver" ]; then
		stale=$((stale+1)); continue
	fi
	dpkg-deb --fsys-tarfile "$deb" | tar -x --no-overwrite-dir -C /
	echo "$ver" > "$markers/$pkg"
	seeded=$((seeded+1))
done
echo "seed.sh: reused $seeded published debs, $stale stale/unknown"
