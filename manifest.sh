#!/usr/bin/env bash
# Print "name=version" for every package in packages.txt plus its whole
# build-dependency closure, sorted. The workflow rebuilds only when this
# output differs from the manifest.txt published in the release.
# Usage: manifest.sh <termux-packages dir> <packages.txt> <arch>
set -euo pipefail
tp=$(realpath "$1"); list=$(realpath "$2"); arch="$3"
cd "$tp"
mapfile -t dirs < <(jq -r 'del(.pkg_format) | keys | .[]' repo.json)

find_dir() {
	local d
	for d in "${dirs[@]}"; do [ -d "$d/$1" ] && { echo "$d/$1"; return; }; done
	echo "manifest.sh: unknown package '$1'" >&2
	return 1
}

paths=()
while read -r p; do
	p="${p%%#*}"; p="${p//[[:space:]]/}"
	[ -z "$p" ] && continue
	pd=$(find_dir "$p")
	paths+=("$pd")
	while read -r _ dep; do paths+=("$dep"); done < <(python3 scripts/buildorder.py "$pd" "${dirs[@]}")
done < "$list"

printf '%s\n' "${paths[@]}" | sort -u | while read -r path; do
	(
		set +eu
		TERMUX_PKG_REVISION=0
		TERMUX_ARCH="$arch"
		. scripts/properties.sh >/dev/null 2>&1
		. "$path/build.sh" >/dev/null 2>&1
		v="$TERMUX_PKG_VERSION"
		if [ "$TERMUX_PKG_REVISION" != 0 ] || [ "$v" != "${v/-/}" ]; then v+="-$TERMUX_PKG_REVISION"; fi
		echo "${path##*/}=$v"
	)
done
