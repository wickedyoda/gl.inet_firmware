# GL-BE14000 firmware decompilation

Two artefacts are reversed here: the GL.iNet Lua bytecode that drives the cloud client, and the
two closed aarch64 binaries that carry the cloud command path and the NAS authentication.

## 1. The Lua bytecode — format and recovery

GL.iNet ships its cloud modules as Lua 5.4 bytecode under `/usr/local/lib/lua/5.4/cloud/`. They are
not readable by stock tools, and the reason is now known exactly:

- a stock Lua 5.4 chunk starts with a **31-byte** header: signature, version, format, `LUAC_DATA`,
  the three size bytes, then the `LUAC_INT` (`0x5678`) and `LUAC_NUM` (`370.5`) verification fields;
- GL's dumper writes only the first **16** bytes and omits `LUAC_INT` / `LUAC_NUM`;
- everything from byte 16 onwards is **stock Lua 5.4**.

`eco2lua.py` prepends the missing header. All 37 modules then parse cleanly with `luac5.4` and
decompile with `cLuaDecompiler` (Coldzer0, supports 5.1–5.5). Recovered sources are in
`src-4.9.2/` and `src-4.9.4/`; `astrowarp-src.diff` is the security diff between them.

### What the source shows

**4.9.2 — the injection sink** (`astrowarp.lua`, `virtual_ip_info` handler):

```lua
local iptable_rule = string.format(
    "iptables -t nat -A %s -d %s -j DNAT --to-destination %s",
    sdwan_ip_mapping_chain, virtualIp, ip)
os.execute(iptable_rule)
```

`virtualIp` and `ip` come straight from the cloud message (`msg.data[i].virtualIp`, `.ip`) and are
concatenated into a shell string passed to `os.execute` — root command injection, no validation.

**4.9.4 — the gate**:

```lua
local shell_risk_path = virtual_ip_info_shell_risk(msg.data)
if shell_risk_path then
  log.err("Reject virtual_ip_info shell syntax at: ", shell_risk_path)
  return ERROR_CODE_INVALID_PARAMETER
end
```

with the validator itself:

```lua
local has_shell_syntax = function(value)
  ...
  if byte <= 32 or byte == 127 or shell_syntax_chars[char] then return true end
  ...
end
```

The same `find_shell_control` / `has_shell_control` pair is applied to `net_config`,
`hosts_config`, `device_net_topology`, `global_ip_set`, `server_latency_detect`,
`query_domain_ip`, `connection_info` and the `data[allowedIps]` field of `net_config`.

### The cloud dispatch path

`base.lua` exposes `cmd = function(value)` which takes `value.base.cmd = {model, method, data}` and
forwards it to the local RPC socket:

```lua
local url = "http://localhost/rpc"      -- port read from /etc/nginx/conf.d/gl.conf
local req = {method = "call", params = {"", module, method, params}}
http.post(url, cjson.encode(req), {headers = {glinet = 1}})
```

So a cloud message is translated directly into an authenticated **local** RPC call — no additional
device-side authentication exists beyond the broker.

## 2. The binaries

`gl_nas_sys` (NAS authentication, vdb-submit-1113491) and `gl-cloud` (the MQTT/cloud daemon) were
decompiled headless with Ghidra 12.2 on JDK 25. The driver script
`/opt/ghidra-scripts/DecompByStrings.java` walks the defined strings, takes the marker set from
`/tmp/ghidra_markers.txt`, resolves cross-references and dumps C for every function that touches
one. Output: `nas-4.9.2.txt`, `nas-4.9.4.txt`, `gl-cloud-4.9.4.txt`.

## Reproducing

```
python3 eco2lua.py base.lua base.luac          # fix the chunk header
luac5.4 -l -l base.luac                        # disassembly
/opt/clua/cLuaDecompiler --dec --lua-version 54 base.luac > base.lua.src
GHIDRA_JAVA_HOME=/opt/jdk25 /opt/ghidra/ghidra_12.2_PUBLIC/support/analyzeHeadless \
  /tmp/ghproj proj -import gl_nas_sys -scriptPath /opt/ghidra-scripts \
  -postScript DecompByStrings.java -deleteProject
```