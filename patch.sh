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

# Backup download sources: wrap upstream termux_download (see cm-download.sh).
here="$(dirname "$(realpath "$0")")"
dl="$1/scripts/build/termux_download.sh"
grep -q '^termux_download() {$' "$dl" || { echo "patch.sh: termux_download() not found in $dl" >&2; exit 1; }
sed -i 's/^termux_download() {$/__cm_orig_termux_download() {/' "$dl"
python3 - "$dl" "$here/cm-download.sh" <<'PY'
import sys
dl, wrap = sys.argv[1], open(sys.argv[2]).read()
s = open(dl).read()
marker = "# Make script standalone"
i = s.find(marker)
s = (s[:i] + wrap + "\n" + s[i:]) if i >= 0 else (s + "\n" + wrap)
open(dl, "w").write(s)
PY
mkdir -p "$1/.cm"
cp "$here/source-mirrors.txt" "$1/.cm/source-mirrors.txt"
[ -n "${CM_SRC_CACHE_URL:-}" ] && echo "$CM_SRC_CACHE_URL" > "$1/.cm/srccache-url"
bash -n "$dl"
echo "backup download sources installed"

# Validate with upstream's own validator.
bash -c ". '$f' >/dev/null && echo \"prefix: \$TERMUX__PREFIX\""
