#!/usr/bin/env bash
# Print "name=version" for every package in packages.txt plus its whole
# build-dependency closure, sorted. Packages whose version here differs from
# the published .deb get rebuilt; the rest are reused.
# Usage: manifest.sh <termux-packages dir> <packages.txt> <arch>
set -euo pipefail
here=$(dirname "$(realpath "$0")")
list=$(realpath "$2"); arch="$3"
cd "$1"
. "$here/lib.sh"

mapfile -t top < <(cm_list "$list")
{
	for pd in "${top[@]}"; do
		echo "$pd"
		python3 scripts/buildorder.py "$pd" "${CM_DIRS[@]}" | awk '{print $2}'
	done
} | sort -u | while read -r path; do
	echo "${path##*/}=$(cm_version "$path" "$arch")"
done
