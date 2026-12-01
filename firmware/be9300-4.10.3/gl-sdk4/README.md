# gl-sdk4 — recovered package stack (be9300 / firmware 4.10.3)

GL.iNet's proprietary **SDK4** userspace (the `gl-sdk4-*` packages behind the admin
UI, GoodCloud hooks, ACL/clients/vpn machinery) is no longer obtainable as an opkg
feed. As of 2026-12-01:

- `https://fw.gl-inet.com/releases/qsdk_v12.5/packages-4.x/ipq53xx/be9300/glinet/Packages.gz`
  returns HTTP 200 with a **1-byte empty gzip** (feed deliberately emptied).
- The same is true for the mt7987a (BR1/MT3600BE) generation feeds.
- `gitlab.com/gl.sdk4.0` — the source group — is login-walled (403 → sign-in).

The only complete public copy lives inside the firmware images themselves. This
branch is that copy, rebuilt into installable `.ipk` archives.

## Provenance

| Item | Value |
|---|---|
| Model | GL.iNet BE9300 (john-router platform, ipq53xx / aarch64_cortex-a53) |
| Firmware | 4.10.3 (`release1-1132-1124-1795504854`), built 2026-11-24 |
| Source image | `https://fw.gl-inet.com/firmware/be9300/release/be9300-4.10.3_release1-1132-1124-1795504854.bin` |
| Image size | 108,780,977 bytes |
| Image SHA-256 | `feff097bad2eca68...` (first 16; full via `sha256sum` after download) |
| Obtained | 2026-12-01, vendor API `https://firmware.gl-i.net/api/be9300/release/version` |

## Contents

- `ipk/` — 118 packages, each a valid opkg `.ipk` (debian-binary + control.tar.gz +
  data.tar.gz), rebuilt from the firmware rootfs using each package's
  `/usr/lib/opkg/info/<pkg>.list` manifest and its stanza in `/usr/lib/opkg/status`.
- `gl-sdk4-manifest.txt` — `name<TAB>version<TAB>file-count` per package, generated
  from the archives themselves (not from status metadata).

## Reproducing

Run `scripts/extract_gl-sdk4.sh` — it downloads the image, carves the rootfs
SquashFS (offset auto-detected via binwalk), and rebuilds every `gl-sdk4-*` package.
Note: outer `.ipk` members are plain tar (`tar xf`, not `xzf`); `.list` paths under
`rootfs-overlay/` must be de-prefixed — those files ARE present in the squashfs at
the stripped path.

## Known caveats

- Versions are `git-YYYY.DDD.HHMMMM-<sha7>-N` build stamps; the embedded sha7
  fragments point at GL's private GitLab commits and cannot be resolved publicly.
- Binaries are **aarch64_cortex-a53** (BE9300). Other SDK4 devices carry near-same
  package *sets* but different arch builds — rerun the script with that model's slug.
- This is firmware-image extraction of publicly distributed binaries — not a leak of
  GL.iNet source code.
