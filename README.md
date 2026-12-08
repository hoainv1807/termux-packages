# termux-packages for CodeMobile

This branch (`codemobile`) holds only the build recipe, not a copy of termux-packages.
Each run of [`.github/workflows/build.yml`](.github/workflows/build.yml):

1. checks out the latest `termux/termux-packages` master;
2. applies [`patch.sh`](patch.sh): app `dev.codemobile.debug`, prefix `.../files/prefix`
   (usr-merge validation off);
3. computes the versions of every package in [`packages.txt`](packages.txt) plus its
   dependency closure ([`manifest.sh`](manifest.sh)) and compares them with the
   `manifest.txt` of the `repo` release;
4. if anything changed (or the run is forced), builds in the official Docker builder and
   publishes the `.deb`s + `Packages`/`Release` as assets of the `repo` release.

Schedule: daily 01:23 UTC; also on every push to this branch and on manual dispatch.

Add a package: append it to `packages.txt` and push.

On the device:

```sh
echo "deb [trusted=yes] https://github.com/hoainv1807/termux-packages/releases/download/repo ./" \
  > $PREFIX/etc/apt/sources.list.d/codemobile.list
apt update && apt install <pkg>
```
