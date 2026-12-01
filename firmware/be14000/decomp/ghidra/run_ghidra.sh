#!/bin/bash
# Headless Ghidra: decompile functions that reference marker strings.
set -u
export GHIDRA_JAVA_HOME=/opt/jdk25
export JAVA_HOME=/opt/jdk25
GH=/opt/ghidra/ghidra_12.2_PUBLIC/support/analyzeHeadless
OUT=/root/firmware/be14000/decomp
mkdir -p "$OUT" /tmp/ghproj

run() {  # run <binary> <markers-file> <outfile> <project>
  if ! file -b "$1" | grep -q '^ELF'; then
    echo "== skip $1: $(file -b "$1") — not an ELF (Lua bytecode is handled by eco2lua.py)"
    return 0
  fi
  cp "$2" /tmp/ghidra_markers.txt
  rm -f /tmp/ghidra_decomp.txt
  "$GH" /tmp/ghproj "$4" -import "$1" -scriptPath /opt/ghidra-scripts \
        -postScript DecompByStrings.java -deleteProject >> /tmp/ghidra_all.log 2>&1
  cp /tmp/ghidra_decomp.txt "$3" 2>/dev/null || echo "no output for $1"
  echo "== done $3: $(wc -l < "$3" 2>/dev/null) lines"
}

NAS_MARK=/tmp/mk_nas.txt
cat > "$NAS_MARK" <<'EOF'
Not find token
token persist write failed
token already exist
add token (load)
/dev/urandom
Auth OK
set samba pwd
GL_NAS_USER_LOGIN
get pwd, name = %s
NAS_API_SET_USER_PWD
EOF

CLOUD_MARK=/tmp/mk_cloud.txt
cat > "$CLOUD_MARK" <<'EOF'
cmd_topic
cmd_json
exec_cmd_key
exec cmd
sys_exec_wait_safe
/etc/mp_ip_mapping_info
login_timestamp
EOF

run /root/firmware/be14000/4.9.4/rootfs/usr/bin/gl_nas_sys "$NAS_MARK" "$OUT/nas-4.9.4.txt" nas494
run /root/firmware/be14000/4.9.2/rootfs/usr/bin/gl_nas_sys "$NAS_MARK" "$OUT/nas-4.9.2.txt" nas492
run /root/firmware/be14000/4.9.4/rootfs/usr/bin/gl-cloud "$CLOUD_MARK" "$OUT/gl-cloud-4.9.4.txt" cloud494

echo "ALL DONE"
ls -l "$OUT"