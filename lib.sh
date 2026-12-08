# Shared helpers; source from inside a termux-packages checkout (cwd = its root).

mapfile -t CM_DIRS < <(jq -r 'del(.pkg_format) | keys | .[]' repo.json)

# cm_pkg_dir <name> -> "packages/<parent>" for a package or subpackage name.
cm_pkg_dir() {
	local d s
	for d in "${CM_DIRS[@]}"; do
		[ -d "$d/$1" ] && { echo "$d/$1"; return 0; }
	done
	for d in "${CM_DIRS[@]}"; do
		s=$(ls "$d"/*/"$1".subpackage.sh 2>/dev/null | head -1 || true)
		[ -n "$s" ] && { dirname "$s"; return 0; }
	done
	return 1
}

# cm_list <packages.txt> -> package dirs in file order, subpackages resolved, deduped.
cm_list() {
	local p d
	declare -A seen=()
	while read -r p; do
		p="${p%%#*}"; p="${p//[[:space:]]/}"
		[ -z "$p" ] && continue
		d=$(cm_pkg_dir "$p") || { echo "unknown package '$p'" >&2; return 1; }
		[ -n "${seen[$d]:-}" ] && continue
		seen[$d]=1
		echo "$d"
	done < "$1"
}

# cm_version <pkg dir> <arch> -> full version exactly as build-package.sh computes it.
cm_version() {
	(
		set +eu
		TERMUX_PKG_REVISION=0
		TERMUX_ARCH="$2"
		. scripts/properties.sh >/dev/null 2>&1
		. "$1/build.sh" >/dev/null 2>&1
		v="$TERMUX_PKG_VERSION"
		if [ "$TERMUX_PKG_REVISION" != 0 ] || [ "$v" != "${v/-/}" ]; then v+="-$TERMUX_PKG_REVISION"; fi
		echo "$v"
	)
}
