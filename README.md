# termux-packages for CodeMobile

This branch (`codemobile`) holds only the build recipe, not a copy of termux-packages.
Each run of [`.github/workflows/build.yml`](.github/workflows/build.yml):

1. checks out the latest `termux/termux-packages` master;
2. applies [`patch.sh`](patch.sh): app `$CM_APP_ID`, prefix `.../files/prefix`
   (usr-merge validation off), and the recipe patches in [`patches/`](patches)
   (git without Tcl/Tk; termux-tools built for the app's paths; libxt's host tool
   built without the prefix's headers; openjdk-17 gets DBL_MAX and its kin for every file; lldb
   depends on lua55, with flang at the same revision as libllvm). A patched package's
   revision is raised by 100 so it never shares a version with upstream's;
3. computes the versions of every package in [`packages.txt`](packages.txt) plus its
   dependency closure ([`manifest.sh`](manifest.sh)) and compares them with the
   `manifest.txt` of the `repo` release;
4. if anything changed (or the run is forced), builds in the official Docker builder and
   publishes the `.deb`s + `Packages`/`Release` as assets of the app's release;
5. makes `bootstrap-aarch64.zip` (+ `.sha256`) from that repo with upstream's
   `generate-bootstraps.sh --add git` (the APK stays minimal; openssh, rsync, nodejs-lts
   and the rest come from the repo with apt) and uploads it to the
   same release. It appears once the bootstrap set (tier 0 of `packages.txt`) is built.

The job runs once per app id:

| App id | Release | Bootstrap |
|---|---|---|
| `dev.codemobile.debug` | [`repo`](../../releases/tag/repo) | `releases/download/repo/bootstrap-aarch64.zip` |
| `dev.codemobile` | [`repo-release`](../../releases/tag/repo-release) | `releases/download/repo-release/bootstrap-aarch64.zip` |

Progress of a running build: `releases/download/<release>/status.txt`.

Schedule: daily 01:23 UTC; also on every push to this branch and on manual dispatch.

Add a package: append it to `packages.txt` and push.

On the device (debug app; use `repo-release` for `dev.codemobile`):

```sh
echo "deb [trusted=yes] https://github.com/hoainv1807/termux-packages/releases/download/repo ./" \
  > $PREFIX/etc/apt/sources.list.d/codemobile.list
apt update && apt install <pkg>
```

## Backup source hosts

If a package's upstream source host is down, `cm-download.sh` (patched into
`scripts/build/termux_download.sh` by `patch.sh`) tries, in order and only when
`build.sh` pins a SHA256: entries in [`source-mirrors.txt`](source-mirrors.txt),
our own `sources` release (every tarball fetched by CI is cached there by SHA256),
the other GNU mirrors, `tarballs.nixos.org/sha256/<hash>`, and
`distfiles.alpinelinux.org`. The checksum is always enforced.
