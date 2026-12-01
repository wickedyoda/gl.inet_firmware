# GL-BE14000 (Flint 4) — upstream OpenWrt snapshot r38668

First upstream OpenWrt build for this board. Not a GL.iNet image: it is built from
`openwrt/openwrt` main by the OpenWrt buildbots, with no vendor stack at all.

- Source: `https://downloads.openwrt.org/snapshots/targets/mediatek/filogic/`
- Version: `r38668-83fbea0d3a`, target `mediatek/filogic`, arch `aarch64_cortex-a53`
- Kernel: **6.18.64**, built 2026-12-01 13:50:30 UTC, GCC 15.3.0, binutils 2.46.1
- Images built 2026-12-01 18:48 UTC; all five sha256 digests verified against the published
  `sha256sums` (the only listed file not fetched is a feed `.apk`, which is not an image)

## Files

| File | Bytes | Purpose |
|---|---|---|
| `...-squashfs-sysupgrade.bin` | 14,315,795 | OpenWrt → OpenWrt upgrade (tar + metadata) |
| `...-squashfs-factory.bin` | 43,048,444 | raw eMMC install (vendor U-Boot / recovery) |
| `...-initramfs-kernel.bin` | 13,795,248 | RAM-only boot for testing |
| `...-preloader.bin` | 242,489 | MT7988 BL2 (eMMC) |
| `...-bl31-uboot.fip` | 909,324 | BL31 + U-Boot FIP |

`files.txt` — 919-path manifest of the rootfs; `packages.txt` — all 182 packages with versions.

## Image contents

- Rootfs 25 MB, **182 packages**, 919 regular files; SquashFS 9,494,528 B inside the sysupgrade tar.
- Package manager is **apk**, not opkg; `/etc/openwrt_release` reports `SNAPSHOT`, taint empty.
- **No web UI**: no `luci`, no `uhttpd`, no `/www`. Management is SSH only (`dropbear 2026.94` on
  port 22, `PasswordAuth on`), and `root:::0:99999:7:::` means no root password is set — first login
  must be console/serial, or the password set before flashing.
- No `/etc/config/network` either; the network is generated at first boot from `board.d`.

### Hardware support present

- **Wi-Fi 7**: `kmod-mt7996e` with `kmod-mt7996-233-firmware` 2026.10.28, `wpad-basic-mbedtls`,
  `iw 6.17`, `wireless-regdb` — mainline mt76, not GL's proprietary `mt_wifi`.
- **Switch**: `bridger` + `kmod-sfp`; Motorcomm YT9224 via the backported DSA driver.
- **PHYs**: `rtl8261c-firmware`, `mt7987-2p5g-phy-firmware`.
- **Front panel**: `mipi-dbi-glinet-gl-be14000` (Sitronix ST7789P3), `kmod-drm-panel-mipi-dbi`,
  `kmod-input-touchscreen-hynitron-cst3530`, and `glinet-panel-ui` (ucode + LVGL) with
  `/etc/config/glinet_panel` — `auto_lock 5` minutes, `idle_mode on`, optional PIN keypad.
- **Offload/crypto**: `kmod-crypto-hw-safexcel`, `mt7988-wo-firmware`, `procd-seccomp`,
  `procd-ujail`.

### Security-relevant package versions

`busybox 1.38.0` · `dnsmasq 2.93` · `dropbear 2026.94` · `musl 1.2.6` · `mbedtls 3.6.8` ·
`zlib 2.3.3` · `json-c 0.19` · `ppp 2.5.5` · `ca-bundle 20260816` · `firewall4 2026.11.08` ·
`hostapd 2026.08.07` · `netifd 2026.10.28` · `procd 2026.11.03`.

**No OpenSSL, no wolfSSL, no strongSwan** — TLS is mbedTLS only (`libustream-mbedtls`), which removes
several entire CVE families present in the GL images.

Firewall defaults: `wan` zone `input REJECT`, `forward DROP`, `masq 1`; `lan` accepts.

## Comparison

| | GL 4.9.4 | GL 4.9.1 clean | OpenWrt r38668 |
|---|---|---|---|
| Kernel | 5.4.281 | 5.4.281 | **6.18.64** |
| Files / packages | 6,340 / 595 | 2,496 / 309 | 919 / 182 |
| Rootfs | 322 MB | 68 MB | 25 MB |
| Web UI | GL + LuCI | LuCI | **none** |
| GL stack (cloud/NAS/AstroWarp/rtty) | yes | no | no |
| OpenSSL / wolfSSL / strongSwan | yes | yes | **no** |
| Wi-Fi driver | MTK `mt_wifi` | MTK `mt_wifi` | mainline `mt7996` |
| Front panel | GL screen UI | none | `glinet-panel-ui` |

## Install caveat

The sysupgrade image is OpenWrt-to-OpenWrt. Coming from GL firmware, the route is the
`factory.bin` through the vendor's U-Boot recovery; the OpenWrt wiki page for this device is an empty
stub, so that path is **unverified**. The board also carries its own BL2/U-Boot artifacts, so a
bootloader-level recovery route exists but has not been tested here.

Support is four weeks old — device support added 2026-11-03, panel UI 2026-11-14, both by
John Crispin. It is a snapshot: package versions and ABI move daily, so pin `83fbea0d3a` for
anything reproducible.
## CVE posture (NVD CPE check, 2026-12-01)

Same method as the other two builds: inventory from the apk database, one CPE query per component at
the installed version, then reachability against the image's own daemons.

| Component | Version | NVD matches | Notes |
|---|---|---|---|
| kernel | 6.18.64 | **13** published since 2026-09-01 (1× 8.8, rest ≤7.8) | upper bound: NVD ranges lag point releases |
| busybox | 1.38.0 | 3 | all MEDIUM/LOW (CVE-2026-38754/38753/38755) |
| dnsmasq | 2.93 | **0** | resolver on the WAN edge |
| dropbear | 2026.94 | **0** | SSH server on 22 |
| ppp | 2.5.5 | **0** | |
| zlib-ng (ships `libz.so.1.3.1`) | 2.3.3 | **0** for zlib-ng; 2 hits if queried as zlib 1.3.1 | different codebase in compat mode — treated as unverified, not as a finding |
| mbedTLS | 3.6.8 | not enumerated | only TLS stack present |

Removed by construction, not patched: the OpenSSL families (38), wolfSSL (70) and strongSwan (11) that
dominated the GL 4.9.1-clean assessment — none of those libraries exist here.

Reachability: `dropbear` (22, password auth, no root password set) and `dnsmasq` (53) are the exposed
daemons; `wan` zone input is REJECT and forward DROP, so nothing is internet-facing by default.

Comparison of the same 90-day window: 5.4.281 (GL builds) = **43** kernel CVEs incl. two 9.8;
6.18.64 (this build) = **13**, none above 8.8.
