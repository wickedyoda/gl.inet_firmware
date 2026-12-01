# gl-sdk4 — recovered package stack (be14000 Flint 4 / firmware 4.11.0-beta6)

Same recovery as the `be9300-gl-sdk4-4.10.3` branch, against the **Flint 4 (GL-BE14000,
MT7988)** build wickedyoda-home actually runs. Two generational differences found:

1. **Packaging changed:** 4.11 is based on OpenWrt 25.12-SNAPSHOT, which replaced
   **opkg with apk** (Alpine Package Keeper). There is no `/usr/lib/opkg/status` —
   the package DB is `/lib/apk/db/installed` (`P:` name fields, `F:`/`R:`/`a:` file
   records with per-file modes, maintainer scripts in `db/scripts.tar.gz`).
   The packages are rebuilt here as valid **APKv2 archives** (`.PKGINFO` +
   `data.tar.gz`), not `.ipk`.
2. **Image container changed:** the sysupgrade `.bin` is no longer a FIT/ITB with a
   carved squashfs — it is a plain **sysupgrade-tar** (`sysupgrade-<compat>/CONTROL`,
   `kernel`, `root`), where `root` is the SquashFS directly.

The package set itself stayed `gl-sdk4-*` — **126 packages** (vs 118 on BE9300).
Per-package `origin:` fields name `feeds/glinet/feeds/glinet/<pkg>`, confirming these
still come from GL's private glinet feed (publicly emptied; see be9300 README).

## Provenance

| Item | Value |
|---|---|
| Model | GL.iNet GL-BE14000 (Flint 4), MT7988 / aarch64_cortex-a53 |
| Firmware | 4.11.0 **beta6** (build 1118, 2026-10-29) — beta/testing channel |
| Source image | `https://fw.gl-inet.com/firmware/be14000/testing/be14000-4.11.0_beta6-1118-1029-1793240152.bin` |
| Image size | 127,932,802 bytes |
| Image SHA-256 | `2f5cbc56d2f6e0d5d403b46f025d872ba067abbf452304d1658fd3313cd4faca` |
| Rootfs SquashFS built | 2026-10-29 01:30:20 UTC |
| Obtained | 2026-12-01 via download center (`dl.gl-inet.com/router/be14000/beta`) |

Note the beta channel is exposed in the download center under **`/testing/`** on
`fw.gl-inet.com`; the `firmware.gl-i.net` API only answers beta *versions*
(`/api/be14000/beta/version` → `4.11.0`, no download line).

## Contents

- `apk/` — 126 `gl-sdk4-*` packages as APKv2 archives (name-version.apk)
- `gl-sdk4-manifest.txt` — `name<TAB>version<TAB>file-count`, generated from the
  archives' actual contents

## Reproducing

`scripts/extract_gl-sdk4.sh` (this branch) handles both layouts: pass an explicit
image URL as the third argument for beta/testing builds. Requires `binwalk` only for
the FIT path; the sysupgrade-tar path needs `tar` + `unsquashfs`.
