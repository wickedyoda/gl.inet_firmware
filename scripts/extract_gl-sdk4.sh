#!/usr/bin/env bash
# Rebuild the gl-sdk4-* package set from a GL.iNet firmware-4 image.
# Usage: extract_gl-sdk4.sh <model-slug> [workdir]
# Tested on: be9300 4.10.3 (2026-12-01). Requires: curl, binwalk, unsquashfs, python3, gzip.
set -euo pipefail
SLUG=${1:?model slug e.g. be9300}
W=${2:-/tmp/gl-sdk4-$SLUG}
mkdir -p "$W"; cd "$W"

# 1. Resolve current release image URL from the vendor API
IMG=$(curl -fsS -m 30 "https://firmware.gl-i.net/api/$SLUG/release/version" \
      | awk -F': ' '/^download:/{print $2}' | tr -d '\r')
[ -n "$IMG" ] || { echo "no download URL in API response"; exit 1; }
echo "image: $IMG"
curl -fSL -m 600 -o firmware.bin "$IMG"
sha256sum firmware.bin

# 2. Carve the MAIN squashfs (largest one; binwalk lists it)
SQ_LINE=$(binwalk firmware.bin | grep -i 'Squashfs' | awk '{
  for (i = 1; i <= NF; i++) if ($i == "size:") s = $(i+1)+0
  if (s > best) { best = s; line = $0 }
} END { print line }')
OFF=$(echo "$SQ_LINE" | awk '{print $1}')
LEN=$(echo "$SQ_LINE" | grep -oE 'size: [0-9]+' | head -1 | awk '{print $2}')
[ -n "$OFF" ] && [ -n "$LEN" ] || { echo "squashfs detection failed"; exit 1; }
echo "squashfs offset=$OFF len=$LEN"
dd if=firmware.bin bs=1 skip="$OFF" count="$LEN" of=rootfs.squashfs status=none
rm -rf rootfs; unsquashfs -d rootfs -q rootfs.squashfs

# 3. Rebuild each gl-sdk4-* package as a valid .ipk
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
    arch = ''
    ctl = f'rootfs/usr/lib/opkg/info/{name}.control'
    if os.path.exists(ctl):
        am = re.search(r'Architecture: (\S+)', open(ctl).read())
        if am: arch = am.group(1)
    else:
        arch = f.get('Architecture', 'aarch64_generic')
    ctrl = f'Package: {name}\nVersion: {f.get("Version","0")}\nArchitecture: {arch}\n'
    for k in ('Depends','Provides','Source','Description'):
        if k in f: ctrl += f'{k}: {f[k]}\n'
    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode='w') as t:
        for p in files: t.add('rootfs/' + p, arcname='./' + p)
    datab = gzip.compress(data.getvalue(), 9); ctrlb = gzip.compress(ctrl.encode())
    out = f"ipk/{name}_{f.get('Version','0')}_{arch}.ipk"
    with tarfile.open(out, 'w') as t:  # outer tar is UNCOMPRESSED
        t.addfile(tarfile.TarInfo('debian-binary'), io.BytesIO(b'2.0\n'))
        ci = tarfile.TarInfo('control.tar.gz'); ci.size = len(ctrlb); t.addfile(ci, io.BytesIO(ctrlb))
        di = tarfile.TarInfo('data.tar.gz'); di.size = len(datab); t.addfile(di, io.BytesIO(datab))
    made += 1
print(f'ipk built: {made}')
PY

# 4. Manifest from the archives themselves
: > gl-sdk4-manifest.txt
for P in ipk/*.ipk; do
  N=$(basename "$P" | cut -d_ -f1); V=$(basename "$P" | cut -d_ -f2)
  C=$(tar xf "$P" data.tar.gz -O 2>/dev/null | tar t 2>/dev/null | grep -vc '/$')
  printf '%s\t%s\t%s files\n' "$N" "$V" "$C" >> gl-sdk4-manifest.txt
done
echo "done: $W/ipk ($(ls ipk | wc -l) packages), manifest + rootfs on disk"
