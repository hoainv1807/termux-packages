# Inserted into upstream scripts/build/termux_download.sh by patch.sh.
# Upstream's function is renamed __cm_orig_termux_download; this wrapper keeps
# its behaviour for the primary URL and, only when that fails AND a SHA256 is
# known, tries backup sources. Every file that ends up verified is copied to
# output/.cm-srccache/<sha256> so CI can publish it to the "sources" release, which is
# itself backup #2 next time.

__cm_dir() { echo "${TERMUX_SCRIPTDIR:-$(pwd)}/.cm"; }

__cm_cache() { # <file> <sha256>
	# Must live under output/: the builder's AppArmor profile denies writes
	# anywhere else in the termux-packages checkout.
	local d; d="${TERMUX_SCRIPTDIR:-$(pwd)}/output/.cm-srccache"
	[[ "$2" =~ ^[0-9a-f]{64}$ ]] || return 0
	[ -f "$1" ] || return 0
	[ "$(stat -c %s "$1" 2>/dev/null || echo 0)" -lt 2000000000 ] || return 0
	mkdir -p "$d" && [ -e "$d/$2" ] || cp -f "$1" "$d/$2" 2>/dev/null || true
}

__cm_alternates() { # <url> <sha256>
	local url="$1" sum="$2" file pkg mu cache gnu_path
	file="${url%%\?*}"; file="${file##*/}"
	pkg="${TERMUX_PKG_NAME:-}"
	# 1) per-package mirrors from source-mirrors.txt ("<pkg> <url>", $TERMUX_PKG_VERSION expanded)
	if [ -n "$pkg" ] && [ -f "$(__cm_dir)/source-mirrors.txt" ]; then
		while read -r p mu; do
			[ "$p" = "$pkg" ] || continue
			mu="${mu//\$\{TERMUX_PKG_VERSION\}/${TERMUX_PKG_VERSION:-}}"
			mu="${mu//\$TERMUX_PKG_VERSION/${TERMUX_PKG_VERSION:-}}"
			echo "$mu"
		done < <(sed 's/#.*//' "$(__cm_dir)/source-mirrors.txt")
	fi
	# 2) our own source cache (release "sources", asset named by sha256)
	cache=$(cat "$(__cm_dir)/srccache-url" 2>/dev/null || true)
	[ -n "$cache" ] && echo "$cache/$sum"
	# 3) other GNU mirrors
	if [[ "$url" =~ ^https?://(ftp\.gnu\.org/gnu|ftpmirror\.gnu\.org|mirrors\.kernel\.org/gnu)/(.*)$ ]]; then
		gnu_path="${BASH_REMATCH[2]}"
		echo "https://ftpmirror.gnu.org/$gnu_path"
		echo "https://mirrors.kernel.org/gnu/$gnu_path"
		echo "https://ftp.gnu.org/gnu/$gnu_path"
	fi
	# 4) content-addressed tarball mirror
	echo "https://tarballs.nixos.org/sha256/$sum"
	# 5) distro distfiles by file name (checksum still enforced)
	[ -n "$file" ] && echo "https://distfiles.alpinelinux.org/distfiles/edge/$file"
}

__cm_fetch() { # <url> <dest> <sha256>  quick attempt, verified
	local tmp; tmp="$2.cm-tmp"
	curl --fail --location --silent --show-error --connect-timeout 20 --retry 2 --retry-delay 5 \
		--speed-limit 1000 --speed-time 60 --output "$tmp" "$1" || { rm -f "$tmp"; return 1; }
	if [ "$(sha256sum "$tmp" | cut -d' ' -f1)" != "$3" ]; then
		echo "cm: checksum mismatch from $1" 1>&2; rm -f "$tmp"; return 1
	fi
	mv -f "$tmp" "$2"
}

termux_download() {
	local url="${1:-}" dest="${2:-}" sum="${3:-SKIP_CHECKSUM}" alt
	if __cm_orig_termux_download "$@"; then
		__cm_cache "$dest" "$sum"
		return 0
	fi
	# Backups are only safe when the content is pinned by a checksum.
	[[ "$sum" =~ ^[0-9a-f]{64}$ ]] || return 1
	[[ "$url" == file://* ]] && return 1
	while read -r alt; do
		[ -z "$alt" ] || [ "$alt" = "$url" ] && continue
		echo "cm: primary failed, trying backup $alt"
		if __cm_fetch "$alt" "$dest" "$sum"; then
			echo "cm: got ${dest##*/} from backup $alt"
			__cm_cache "$dest" "$sum"
			return 0
		fi
	done < <(__cm_alternates "$url" "$sum")
	echo "cm: all backup sources failed for $url" 1>&2
	return 1
}
