#!/usr/bin/env bash
# Re-target an upstream termux-packages checkout at the CodeMobile app:
#   app package  $CM_APP_ID (dev.codemobile.debug or dev.codemobile; default the debug app)
#   prefix       /data/data/$CM_APP_ID/files/prefix   (not .../files/usr)
# and apply the recipe patches in patches/.
# Usage: CM_APP_ID=<app id> patch.sh <termux-packages dir>
# Fails loudly if upstream changed properties.sh or a recipe so a patch no longer applies.
set -euo pipefail
f="$1/scripts/properties.sh"
app="${CM_APP_ID:-dev.codemobile.debug}"
case "$app" in
	dev.codemobile|dev.codemobile.debug) ;;
	*) echo "patch.sh: unknown app id '$app'" >&2; exit 1 ;;
esac

sub() { # <var> <old> <new>
	local line_old="$1=\"$2\"" line_new="$1=\"$3\""
	sed -i "s|^${line_old}\$|${line_new}|" "$f"
	if ! grep -qx "$line_new" "$f"; then
		echo "patch.sh: '$line_old' not found in properties.sh (upstream changed it)" >&2
		exit 1
	fi
}

sub __TERMUX_BUILD_PROPS__VALIDATE_TERMUX_PREFIX_USR_MERGE_FORMAT true false
sub TERMUX_APP__PACKAGE_NAME com.termux "$app"
sub TERMUX__PREFIX_SUBDIR usr prefix

here="$(dirname "$(realpath "$0")")"

# Recipe patches (git without Tcl/Tk; termux-tools built for the app's paths; libxt's
# host tool built without the prefix's headers; openjdk-17 gets DBL_MAX and its kin for every file;
# lldb depends on lua55, with flang at the same revision as libllvm).
# A patched package gets its revision raised by 100, so its version never equals
# upstream's and a deb built from the unpatched recipe is never reused for it.
git -C "$1" apply "$here"/patches/*.patch
for d in $(sed -n 's|^diff --git a/packages/\([^/]*\)/.*|\1|p' "$here"/patches/*.patch | sort -u); do
	cat >> "$1/packages/$d/build.sh" <<'REV'

# CodeMobile: recipe patched (patches/*.patch in the codemobile branch).
TERMUX_PKG_REVISION=$(( ${TERMUX_PKG_REVISION:-0} + 100 ))
REV
	echo "patched recipe: $d"
done

# Backup download sources: wrap upstream termux_download (see cm-download.sh).
dl="$1/scripts/build/termux_download.sh"
grep -q '^termux_download() {$' "$dl" || { echo "patch.sh: termux_download() not found in $dl" >&2; exit 1; }
sed -i 's/^termux_download() {$/__cm_orig_termux_download() {/' "$dl"
# Primary host: 3 attempts total (curl --retry 2), 10 s connect timeout, no extra
# 60 s retry rounds, so a dead host falls through to the backups in ~40 s.
sed -i 's/--retry 5 /--retry 2 /; s/--connect-timeout 30 /--connect-timeout 10 /; s/^\(\t*\)local retry=2$/\1local retry=0/' "$dl"
grep -q -- '--retry 2 ' "$dl" && grep -q -- '--connect-timeout 10 ' "$dl" && grep -q 'local retry=0' "$dl" || {
	echo "patch.sh: could not shorten primary retries in $dl (upstream changed it)" >&2; exit 1; }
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
