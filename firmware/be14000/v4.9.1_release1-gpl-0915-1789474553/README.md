# GL-BE14000 (Flint 4) — 4.9.1 "clean" / GPL reference image

Vendor "Clean" build for `gl-be14000`, published by GL.iNet on 2026-09-16 as the GPL/reference
release. It is a **flashable sysupgrade image**, not source code — the `-gpl` in the filename is
the license tag, not an archive of sources.

- File: `be14000-4.9.1_release1-gpl-0915-1789474553.bin.tar` (27,915,582 bytes)
- SHA-256: `a828f3a041de56227c7761ab453c9dfcf87c3556458338eb97bc1aa54174a788`
- Vendor page: `https://firmware.gl-i.net/be14000` → Clean 4.9.1, released 2026-09-16
- Changelog, verbatim: "This release provides a clean OpenWrt firmware image."

## Image layout

```
sysupgrade-gl-be14000/
├── CONTROL   17 B      BOARD=gl-be14000
├── kernel    3,909,483 B   LZMA-strapped arm64 Image + DTB
└── root     23,991,880 B   SquashFS 4.0, xz, 262144 block size, 2,496 inodes
```

Unpack:

```sh
tar -xf be14000-4.9.1_release1-gpl-0915-1789474553.bin.tar
unsquashfs -d rootfs sysupgrade-gl-be14000/root
```

## Build identity

- OpenWrt 21.02-SNAPSHOT `r0-67bac4a`, target `mediatek/mt7988`, `aarch64_cortex-a53`
- taint: `no-all` — no vendor overrides in the base tree (the vendor 4.9.4 image reads `busybox override`)
- Kernel 5.4.281, `#0 SMP Tue Sep 15 11:12:34 2026`, built by `pan.li@gl-System-Product-Name`,
  gcc 8.4.0 (OpenWrt GCC 8.4.0 r0-b69852f)
- Rootfs 68 MB, 2,084 regular files, 2496 filesystem entries, 309 packages, 419 ELF, 35 Lua files
- No `/etc/glversion` — this is not a GL management build
- Timestamps are internally consistent (2026-09-15). The vendor 4.9.4 image reports 2025-10-10 while
  its filename epoch says 2026-11-24; this clean image shows what a consistent build stamp looks like.

## What is present

- **Full MediaTek Wi-Fi 7 stack**: `mt7990`, `mt7991`, `mt_wifi`, `mt_wifi_osal`, `mtk_warp`,
  `mtk_wed`, `mtqos`, `mt_spectrum`, `mtk_hwifi`, plus firmware blobs `WIFI_MT7990_*`,
  `WIFI_RAM_CODE_MT7990_1_1.bin`, `7988_WOCPU{0,1}_RAM_CODE_release.bin`,
  `MT7990_iPAiLNA_EEPROM.bin`. Runtime packages `be14000-mtk-wifi-runtime`,
  `be14000-mtk-network-runtime`, `be14000-mtk-phy-runtime`.
- **LuCI** (`luci`, `luci-base`) served by `uhttpd` on 80/443 with `rfc1918_filter 1`.
- `wpad`/`hostapd`, `iw` (present here; absent from the vendor build), `mapd`, `1905d`, `fwdd`,
  `strongSwan` (`swanctl`), `dnsmasq`, `dropbear` on 22 with `PasswordAuth on`.
- Stock firewall defaults: `input ACCEPT`, `forward REJECT`, `wan` zone `input REJECT`.

## What is absent — the security-relevant part

All 129 `gl-sdk4-*` / `kmod-gl-*` packages are gone, and with them every component involved in the
November 2026 advisory set:

| Component | Vendor 4.9.4 | This image |
|---|---|---|
| `gl-cloud` (GoodCloud/MQTT client) | present | **absent** |
| `gl_nas_sys` (NAS auth, vdb-submit-1113491) | present | **absent** |
| `atp` / `AstroWarp` (`virtual_ip_info` RCE) | present | **absent** |
| `rtty` (TLS verification bypass) | present | **absent** |
| `gl-sdk4-system-check` (incident cleanup) | present | **absent** |
| `gl_screen` (front panel), DDNS, parental control, mesh UI, AdGuard UI, VPN UI | present | **absent** |

So the four November vulnerabilities are not "fixed" here — the code that carried them does not exist
in this build. That is a genuinely smaller attack surface, not a patched one.

## What that costs

- Management moves to LuCI; there is no GL dashboard, no GoodCloud, no mesh wizard, no DDNS client,
  no parental controls, no front-panel UI.
- The userland is 2026-09-15 vintage on an OpenWrt 21.02 base: `dropbear 2020.81`, `busybox 1.33.2`,
  `uhttpd 2021-03-21`. The kernel was built before CVE-2026-99288 was published, so the NoisyTCP fix
  is **not** in it. Neither is the November CA-store rotation (`ca-bundle 20260816`) or the tor bump.
- No vendor malware-cleanup script and no vendor support path for this image.

## Relevance to a rebuild

This image is the evidence that the board's open-source stack exists and boots: MTK Wi-Fi runtime,
LuCI, stock firewall. A from-source OpenWrt build for `gl-be14000` is therefore conceivable from GL's
`gl-openwrt` mirror plus the MTK Wi-Fi runtime packages. A rebuild of the *GL management stack* is
not — those packages ship as closed binaries and the feeds repository is empty.