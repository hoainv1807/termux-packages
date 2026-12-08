Flat apt repo of Termux packages rebuilt for the CodeMobile app
(prefix `/data/data/dev.codemobile.debug/files/prefix`, aarch64).
Built automatically by `.github/workflows/build.yml` on the `codemobile` branch.

```sh
echo "deb [trusted=yes] https://github.com/hoainv1807/termux-packages/releases/download/repo ./" \
  > $PREFIX/etc/apt/sources.list.d/codemobile.list
apt update && apt install jq
```
