#!/usr/bin/env bash
# Rebuild the gl-sdk4-* package set from a GL.iNet firmware-4 image.
# Usage: extract_gl-sdk4.sh <model-slug> [workdir] [image-url]
#   image-url: skip the API lookup (required for beta/testing builds, whose
#   download links the API withholds; find them at dl.gl-inet.com/router/<slug>/beta
#   — files live under https://fw.gl-inet.com/firmware/<slug>/testing/...)
# Handles both packaging generations:
#   <=4.10.x: FIT/ITB container, carve largest SquashFS (binwalk), opkg DB -> .ipk
#   4.11.x  : OpenWrt 25.12 sysupgrade-TAR (root member = SquashFS), apk DB -> .apk
# Requires: curl, unsquashfs, python3, gzip (+ binwalk for FIT images).
set -euo pipefail
SLUG=${1:?model slug e.g. be9300 or be14000}
W=${2:-/tmp/gl-sdk4-$SLUG}
mkdir -p "$W"; cd "$W"

# 1. Resolve image URL (release API only; beta needs explicit URL)
if [ $# -ge 3 ]; then IMG=$3; else
IMG=$(curl -fsS -m 30 "https://firmware.gl-i.net/api/$SLUG/release/version" \
      | awk -F': ' '/^download:/{print $2}' | tr -d '\r')
fi
[ -n "${IMG:-}" ] || { echo "no download URL in API response"; exit 1; }
echo "image: $IMG"
curl -fSL -m 600 -o firmware.bin "$IMG"
sha256sum firmware.bin

# 2. Get the root SquashFS: sysupgrade-tar (4.11+) or FIT squashfs (<=4.10)
if head -c 16 firmware.bin | grep -q '^sysupgrade-'; then
  echo "layout: sysupgrade-tar (OpenWrt 25.12 generation)"
  ROOT_MEMBER=$(tar tf firmware.bin | grep '/root$' | head -1)
  [ -n "$ROOT_MEMBER" ] || { echo "no root member in tar"; exit 1; }
  tar xf firmware.bin "$ROOT_MEMBER" --strip-components=1 -O > rootfs.squashfs
else
  echo "layout: FIT image — carving largest SquashFS"
  SQ_LINE=$(binwalk firmware.bin | grep -i 'Squashfs' | awk '{
    for (i = 1; i <= NF; i++) if ($i == "size:") s = $(i+1)+0
    if (s > best) { best = s; line = $0 }
  } END { print line }')
  OFF=$(echo "$SQ_LINE" | awk '{print $1}')
  LEN=$(echo "$SQ_LINE" | grep -oE 'size: [0-9]+' | head -1 | awk '{print $2}')
  [ -n "$OFF" ] && [ -n "$LEN" ] || { echo "squashfs detection failed"; exit 1; }
  dd if=firmware.bin bs=1 skip="$OFF" count="$LEN" of=rootfs.squashfs status=none
fi
rm -rf rootfs; unsquashfs -d rootfs -q rootfs.squashfs

# 3. Rebuild packages from whichever package DB the rootfs carries
if [ -f rootfs/usr/lib/opkg/status ]; then
  echo "pkgdb: opkg -> .ipk"
  mkdir -p ipk
  python3 - << 'PY'
import os, re, tarfile, gzip, io
status = open('rootfs/usr/lib/opkg/status', encoding='utf8', errors='replace').read()
made = 0
for stanza in status.split('\n\n'):
    m = re.search(r'^Package: (gl-sdk4-\S+)', stanza, re.M)
    if not m: continue
    name = m.group(1)
    f = dict(re.findall(r'^(\w[\w -]*?): (.*)$', stanza, re.M))
    listf = f'rootfs/usr/lib/opkg/info/{name}.list'
    if not os.path.exists(listf):
        print(f'!! no .list for {name}'); continue
    files = []
    for l in open(listf):
        p = l.strip().lstrip('/')
        if p.startswith('rootfs-overlay/'): p = p[len('rootfs-overlay/'):]
        if os.path.exists('rootfs/' + p): files.append(p)
    arch = f.get('Architecture', 'aarch64_generic')
    ctl = f'rootfs/usr/lib/opkg/info/{name}.control'
    if os.path.exists(ctl):
        am = re.search(r'Architecture: (\S+)', open(ctl).read())
        if am: arch = am.group(1)
    ctrl = f'Package: {name}\nVersion: {f.get("Version","0")}\nArchitecture: {arch}\n'
    for k in ('Depends','Provides','Source','Description'):
        if k in f: ctrl += f'{k}: {f[k]}\n'
    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode='w') as t:
        for p in files: t.add('rootfs/' + p, arcname='./' + p)
    datab = gzip.compress(data.getvalue(), 9); ctrlb = gzip.compress(ctrl.encode())
    with tarfile.open(f"ipk/{name}_{f.get('Version','0')}_{arch}.ipk", 'w') as t:  # outer tar UNCOMPRESSED
        t.addfile(tarfile.TarInfo('debian-binary'), io.BytesIO(b'2.0\n'))
        ci = tarfile.TarInfo('control.tar.gz'); ci.size = len(ctrlb); t.addfile(ci, io.BytesIO(ctrlb))
        di = tarfile.TarInfo('data.tar.gz'); di.size = len(datab); t.addfile(di, io.BytesIO(datab))
    made += 1
print(f'ipk built: {made}')
PY
  : > gl-sdk4-manifest.txt
  for P in ipk/*.ipk; do
    N=$(basename "$P" | cut -d_ -f1); V=$(basename "$P" | cut -d_ -f2)
    C=$(tar xf "$P" data.tar.gz -O 2>/dev/null | tar t 2>/dev/null | grep -vc '/$')
    printf '%s\t%s\t%s files\n' "$N" "$V" "$C" >> gl-sdk4-manifest.txt
  done

elif [ -f rootfs/lib/apk/db/installed ]; then
  echo "pkgdb: apk -> .apk (OpenWrt 25.12 generation)"
  mkdir -p apk
  python3 - << 'PY'
import os, re, tarfile, gzip, io
db = open('rootfs/lib/apk/db/installed', encoding='utf8', errors='replace').read()
pkgs = {}
for b in re.split(r'\n(?=C:)', db):
    m = re.search(r'^P:(gl-sdk4-\S+)', b, re.M)
    if not m: continue
    name = m.group(1)
    def gg(tag):
        mm = re.search(rf'^{tag}:(.*)$', b, re.M)
        return mm.group(1).strip() if mm else ''
    files, curdir = [], ''
    for line in b.splitlines():
        if line.startswith('F:'): curdir = line[2:].strip()
        elif line.startswith('R:'):
            nm = line[2:].strip()
            files.append([os.path.join(curdir, nm) if nm else curdir, None, None, None])
        elif line.startswith('a:') and files:
            u, gr, md = line[2:].strip().split(':')
            files[-1][1], files[-1][2], files[-1][3] = int(md, 8) if md else None, int(u), int(gr)
    pkgs[name] = dict(ver=gg('V'), arch=gg('A'), dep=gg('D'), origin=gg('o'), files=files)
for name, f in pkgs.items():
    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode='w') as t:
        for path, mode, uid, gid in f['files']:
            src = 'rootfs/' + path
            if not os.path.exists(src): continue
            ti = t.gettarinfo(src, arcname='/' + path)
            if mode is not None: ti.mode = mode
            ti.uid, ti.gid = uid or 0, gid or 0
            if ti.isreg():
                with open(src, 'rb') as fh: t.addfile(ti, fh)
            else: t.addfile(ti)
    datab = gzip.compress(data.getvalue(), 9)
    pkginfo = f"pkgname={name}\npkgver={f['ver']}\narch={f['arch']}\ntimestamp=0\nsize={len(datab)}\n"
    for d in f['dep'].split(): pkginfo += f"depend={d}\n"
    if f['origin']: pkginfo += f"origin={f['origin'][2:]}\n"
    with tarfile.open(f"apk/{name}-{f['ver']}.apk", 'w') as t:
        pi = tarfile.TarInfo('.PKGINFO'); pi.size = len(pkginfo.encode()); t.addfile(pi, io.BytesIO(pkginfo.encode()))
        di = tarfile.TarInfo('data.tar.gz'); di.size = len(datab); t.addfile(di, io.BytesIO(datab))
print(f'apks built: {len(pkgs)}')
with open('gl-sdk4-manifest.txt', 'w') as fo:
    for name in sorted(pkgs):
        f = pkgs[name]
        n = sum(1 for p, _, _, _ in f['files'] if os.path.isfile('rootfs/' + p))
        fo.write(f"{name}\t{f['ver']}\t{n} files\n")
PY
else
  echo "no opkg or apk package DB found in rootfs"; exit 1
fi
echo "done: $W — $(wc -l < gl-sdk4-manifest.txt) packages, manifest + rootfs on disk"
