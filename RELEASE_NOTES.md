Flat apt repo of Termux packages rebuilt for the CodeMobile app
(prefix `/data/data/<app id>/files/prefix`, aarch64; the app id is in this release's title:
`repo` is `dev.codemobile.debug`, `repo-release` is `dev.codemobile`).
`bootstrap-aarch64.zip` is the app's bootstrap, made from this repo.
Built automatically by `.github/workflows/build.yml` on the `codemobile` branch.

```sh
echo "deb [trusted=yes] https://github.com/hoainv1807/termux-packages/releases/download/repo ./" \
  > $PREFIX/etc/apt/sources.list.d/codemobile.list
apt update && apt install jq
```
