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
## 3. Findings from the decompiled code

### The cloud door, in source

`gl-cloud` is itself a Lua 5.4 script (not an ELF), so it decompiled completely — 1,170 lines.
Inbound handling:

```lua
local parse_mqtt_msg = function(data)
  if data:sub(1, 2) ~= "GL" then return nil end
  local mt = data:byte(3)
  data = data:sub(7)
  if mt == MSG_TYPE_PLAIN then return data end      -- plaintext accepted
  if mt ~= MSG_TYPE_AES then return nil end
  data, err = cloud.decrypt(data)
  if not data then log.err("decrypt fail: " .. err) return nil end
end
```

```lua
publish = function(msg)
  local payload = parse_mqtt_msg(msg.payload)
  if not payload then log.err("invalid msg from:", msg.topic) return end
  local valid, err_msg = pcall(cjson.decode, payload)
  if not valid then return end
  payload = cjson.decode(payload)
  eco.run(handle_request, mqtt, msg, payload)       -- no sender check
end
```

There is **no signature, HMAC, nonce, timestamp or owner check on inbound messages**. `get_sign()`
exists, but it is used for outbound calls to the cloud API, not for validating commands.
`handle_request` splits the topic on `/` and dispatches `attribute/set_request` straight into the
registered `set_callback` functions. The only thing between the internet and a root-capable RPC is the
broker's topic ACL — exactly what vdb-submit-1112985 broke.

Downstream, `base.lua` forwards cloud commands into the local RPC socket:

```lua
local req = {method = "call", params = {"", module, method, data}}
http.post("http://localhost/rpc", cjson.encode(req), {headers = {glinet = 1}})
```

### The NAS authentication, in source

`gl_nas_sys` is the closed ELF in this path. Ghidra recovered the 4.9.2 auth function (`user.c:0x9cb`)
and the 4.9.4 token manager (`token.c:0x1d1`):

- **4.9.2** builds and runs a shell command to hash the password:
  `snprintf(buf, 0x100, "openssl passwd -%d -salt '%s' '%s' > %s", algo, salt, password, "/tmp/gl_nas/pwd")`
  then execs it and reads the result back — password material passing through a shell string.
- **4.9.4** replaces that path with a token manager: `open("/dev/urandom")`, `read(fd, buf, 0x10)` —
  **16 random bytes** — registered through `token manager add` and persisted. A login token can no
  longer be predicted or enumerated from a timestamp.

### AstroWarp, in source

`astrowarp-src.diff` is the 4.9.2 → 4.9.4 security diff. The vulnerable sink in 4.9.2:

```lua
local iptable_rule = string.format(
  "iptables -t nat -A %s -d %s -j DNAT --to-destination %s",
  sdwan_ip_mapping_chain, virtualIp, ip)
os.execute(iptable_rule)
```

`virtualIp` and `ip` come straight from `msg.data[i]` — the cloud message — straight into a shell
string. 4.9.4 gates the handler with `virtual_ip_info_shell_risk(msg.data)` and the
`has_shell_syntax` / `find_shell_control` validators, and applies the same check to `net_config`,
`hosts_config`, `device_net_topology`, `global_ip_set`, `query_domain_ip`,
`server_latency_detection` and `connection_info`.

### Toolchain notes

- `gl-cloud` could not be imported into Ghidra because it is Lua bytecode, not an ELF — it was
  decompiled with the Lua toolchain instead.
- Ghidra 12.2 requires **JDK 25** (`application.java.min=25`); Debian ships 21, so Temurin 25 is
  installed at `/opt/jdk25` and passed via `GHIDRA_JAVA_HOME`.
