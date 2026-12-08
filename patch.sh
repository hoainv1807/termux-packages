#!/usr/bin/env bash
# Re-target an upstream termux-packages checkout at the CodeMobile app:
#   app package  dev.codemobile.debug
#   prefix       /data/data/dev.codemobile.debug/files/prefix   (not .../files/usr)
# Usage: patch.sh <termux-packages dir>
# Fails loudly if upstream changed properties.sh so a line no longer matches.
set -euo pipefail
f="$1/scripts/properties.sh"

sub() { # <var> <old> <new>
	local line_old="$1=\"$2\"" line_new="$1=\"$3\""
	sed -i "s|^${line_old}\$|${line_new}|" "$f"
	if ! grep -qx "$line_new" "$f"; then
		echo "patch.sh: '$line_old' not found in properties.sh (upstream changed it)" >&2
		exit 1
	fi
}

sub __TERMUX_BUILD_PROPS__VALIDATE_TERMUX_PREFIX_USR_MERGE_FORMAT true false
sub TERMUX_APP__PACKAGE_NAME com.termux dev.codemobile.debug
sub TERMUX__PREFIX_SUBDIR usr prefix

# Source URL overrides (srcurl-overrides.txt next to this script).
ovr="$(dirname "$(realpath "$0")")/srcurl-overrides.txt"
if [ -f "$ovr" ]; then
	while read -r pkg url; do
		pkg="${pkg%%#*}"
		[ -z "$pkg" ] && continue
		b=$(ls "$1"/*/"$pkg"/build.sh 2>/dev/null | head -1 || true)
		if [ -z "$b" ] || ! grep -q '^TERMUX_PKG_SRCURL=' "$b"; then
			echo "patch.sh: override for '$pkg' skipped (no single-line TERMUX_PKG_SRCURL)" >&2
			continue
		fi
		sed -i "s|^TERMUX_PKG_SRCURL=.*|TERMUX_PKG_SRCURL=\"$url\"|" "$b"
		echo "srcurl override: $pkg -> $(grep '^TERMUX_PKG_SRCURL=' "$b")"
	done < "$ovr"
fi

# Validate with upstream's own validator.
bash -c ". '$f' >/dev/null && echo \"prefix: \$TERMUX__PREFIX\""
