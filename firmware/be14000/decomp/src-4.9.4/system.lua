-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "system.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local uci = require("uci")
local M = {attributes = {},
           commands = {},
           events = {},
           escape_shell_arg = function(arg)
  return "'" .. arg:gsub("'", "'\\''") .. "'"
end}
M.attributes.system = {get_callback = function()
  local resp = utils.call_rpc("system", "get_timezone_config")
  local c = uci.cursor()
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local timezone = resp.zonename
  if timezone == "" then
    timezone = "UTC"
  end
  local hostname = c:get("system", "@system[0]", "hostname") or ""
  local security_rule = c:get("oui-httpd", "main", "security_rule") or "0"
  return {timezone = timezone, hostname = hostname, security_rule = security_rule}
end,
                       set_callback = function(values)
  if values.timezone then
    local value = values.timezone
    local zone = {}
    local timezone = value
    local zonename, timezone = split(timezone)
    if zonename and timezone then
      do
        zone.zonename = zonename
        zone.timezone = timezone
      else
        zone.zonename = "UTC"
        zone.timezone = "UTC"
      end
      local resp = utils.set_rpc("system", "set_timezone_config", zone)
      if resp and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
    if values.strong_password or values.weak_password then
      local password = values.strong_password or values.weak_password
    end
    do
      local escaped_password = M.escape_shell_arg(password)
      local command = table.concat({"(echo ", escaped_password, "; sleep 1; echo ", escaped_password, ") | passwd -a sha256"})
      os.execute(command)
      ubus.call("gl-session", "clear_session")
      os.execute("/etc/init.d/dropbear shutdown")
      os.execute("/etc/init.d/dropbear restart")
      os.execute("/etc/init.d/rtty stop")
      os.execute("rm -rf /tmp/luci*")
      os.execute("/etc/init.d/uhttpd restart")
      os.execute("/etc/init.d/rpcd restart")
    end
    if values.hostname and is_2b then
    end
    do
      local c = uci.cursor()
      c:set("system", "@system[0]", "hostname", values.hostname)
      c:commit("system")
    end
  end
  ubus.send("gl-cloud", {feature = "system"})
  return {code = 0}
end}
M.commands.system = {}
M.events.system = {}
return M
-- [nested proto at depth 1] --
function (str)  -- ?:14
  if str == nil or str == "" then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local res = str:find(":")
  if res == nil then
    return CLOUD_ERR_INVALID_PARAMETER
  else
    local first_param = str:sub(1, res - 1)
    local second_param = str:sub(res + 1)
    return first_param, second_param
  end
end

