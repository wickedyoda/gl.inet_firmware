-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "base.luac" was compiled with Lua 5.4 --

local cjson = require("cjson")
local log = require("eco.log")
local uci = require("uci")
local utils = require("cloud.utils")
local file = require("eco.file")
local http = require("eco.http.client")
local sys = require("eco.sys")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local get_nginx_port = function()
  local conf = file.readfile("/etc/nginx/conf.d/gl.conf") or ""
  local port = conf:match("listen (%d+);")
  return port and tonumber(port)
end
local call_rpc_base = function(module, method, params)
  local port = get_nginx_port()
  if not port then
    log.err("get nginx port fail")
    return nil
  end
  local url = "http://localhost/rpc"
  if port ~= 80 then
    url = string.format("http://localhost:%d/rpc", port)
  end
  local req = {method = "call",
               params = {"", module, method, params}}
  local resp, err = http.post(url, cjson.encode(req), {headers = {glinet = 1}})
  if not resp then
    log.err("call", module .. "." .. method, "fail:", err)
    return nil
  end
  if resp.code ~= 200 then
    log.err("call", module .. "." .. method, "fail with http code:", resp.code)
    return nil
  end
  if not resp.body then
    log.err("no body response")
    return nil
  end
  return utils.cjson_decode_safe(resp.body)
end
M.attributes.base = {get_callback = function()
  local c = uci.cursor()
  local device_name = c:get("system", "@system[0]", "hostname")
  local netmode = c:get("glconfig", "general", "mode") or "router"
  local load_info = utils.call_rpc("system", "get_status")
  if load_info == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local uptime = load_info.system.uptime
  local load_average = load_info.system.load_average
  local memory_total = load_info.system.memory_total
  local memory_buff_cache = load_info.system.memory_buff_cache
  local memory_free = load_info.system.memory_free
  local device_id = file.readfile("/proc/gl-hw-info/device_ddns", "*l") or ""
  local compile_time = sys.sh("date -u -d \"$(cat /etc/version.date)\" +\"%s\"") or ""
  compile_time = string.gsub(compile_time, "\n", "")
  local compile_time_utc = tonumber(compile_time) - 57600
  compile_time = tostring(compile_time_utc)
  local model = utils.get_device_model() or ""
  local sn = file.readfile("/proc/gl-hw-info/device_sn", "*l") or ""
  local version = file.readfile("/etc/glversion", "*l") or ""
  local version_type = file.readfile("/etc/version.type", "*l") or ""
  local country_code = file.readfile("/proc/gl-hw-info/country_code", "*l") or ""
  if country_code == "" then
    country_code = "US"
  end
  local firmware_type = file.readfile("/etc/firmware_type", "*l") or ""
  return {compile_time = compile_time, device_id = device_id, model = model, sn = sn, version = version, version_type = version_type, device_name = device_name, uptime = uptime, load_average = load_average, memory_total = memory_total, memory_buff_cache = memory_buff_cache, memory_free = memory_free, country_code = country_code, firmware_type = firmware_type, netmode = netmode}
end}
M.commands.base = {reboot = function()
  local resp = utils.call_rpc("system", "reboot")
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                   reset = function()
  local resp = utils.call_rpc("system", "reset_firmware")
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                   rpc = function(value)
  if not value or not value.base.rpc then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local model = value.base.rpc[1]
  local method = value.base.rpc[2]
  local data = value.base.rpc[3] or ""
  local result = {[1] = model,
                  [2] = method}
  if data == "" then
    do
      local resp = call_rpc_base(model, method)
      if resp == nil then
        return CLOUD_ERR_RPC_CALL_FAIL
      end
      if resp then
        result[3] = resp
      end
      return result
    end
  end
  do
    local resp = call_rpc_base(model, method, data)
    if resp == nil then
      return CLOUD_ERR_RPC_CALL_FAIL
    end
    if resp then
      result[3] = resp
    end
    return result
  end
end,
                   cmd = function(value)
  if not value or not value.base.cmd then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local model = value.base.cmd[1]
  local method = value.base.cmd[2]
  local data = value.base.cmd[3] or ""
  if data == "" then
    do
      local resp = call_rpc_base(model, method)
      if resp == nil then
        return CLOUD_ERR_RPC_CALL_FAIL
      end
    end
  end
  do
    local resp = call_rpc_base(model, method, data)
    if resp == nil then
      return CLOUD_ERR_RPC_CALL_FAIL
    end
  end
end}
M.events.base = {}
return M

