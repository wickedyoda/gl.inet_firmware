-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "goodcloud.luac" was compiled with Lua 5.4 --

local uci = require("uci")
local utils = require("cloud.utils")
local file = require("eco.file")
local ubus = require("eco.ubus")
local time = require("eco.time")
local M = {attributes = {},
           commands = {},
           events = {},
           bind_info = function(params)
  local username = params.username or ""
  local email = params.email or ""
  local bindtime = params.bindtime or ""
  local bindtype = params.bindType or ""
  local c = uci.cursor()
  c:set("gl-cloud", "@cloud[0]", "username", username)
  c:set("gl-cloud", "@cloud[0]", "email", email)
  c:set("gl-cloud", "@cloud[0]", "bindtime", bindtime)
  c:set("gl-cloud", "@cloud[0]", "bindtype", bindtype)
  c:commit("gl-cloud")
  file.sync()
  local resp = utils.call_rpc("cloud", "get_config")
  if resp then
    if resp.bindtype == "" and file.access("/etc/config/mptun") and utils.check_sdwan_enable() then
      utils.stop_sdwan()
      file.sync()
    end
    t10 = {name = "cloud.status", data = resp}
    ubus.call("gl-session", "notify", t10)
  end
end,
           unbind = function()
  local c = uci.cursor()
  c:delete("gl-cloud", "@cloud[0]", "username")
  c:delete("gl-cloud", "@cloud[0]", "email")
  c:delete("gl-cloud", "@cloud[0]", "bindtime")
  c:delete("gl-cloud", "@cloud[0]", "bindtype")
  c:commit("gl-cloud")
  if file.access("/etc/config/mptun") and utils.check_sdwan_enable() then
    utils.stop_sdwan()
  end
  file.sync()
  local resp = utils.call_rpc("cloud", "get_config")
  if resp then
    t5 = {name = "cloud.status", data = resp}
    ubus.call("gl-session", "notify", t5)
  end
  ubus.call("gl-cloud", "reconnect")
end}
M.attributes.goodcloud = {get_callback = function()
  local resp = utils.call_rpc("cloud", "get_config")
  local local_access_config = utils.call_rpc("local-access", "get_config")
  if not resp or not local_access_config then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local goodcloud = {cloud_enable = resp.cloud_enable,
                     username = resp.username,
                     email = resp.email,
                     bindtime = resp.bindtime,
                     rtty_ssh = resp.rtty_ssh,
                     rtty_web = resp.rtty_web,
                     http_port = local_access_config.http_port,
                     https_port = local_access_config.https_port,
                     redirect_https = local_access_config.redirect_https}
  return goodcloud
end}
M.commands.goodcloud = {set_config = function(value)
  if not value or not value.goodcloud.set_config then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("cloud", "set_config", value.goodcloud.set_config)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                        bind_goodcloud = function(value)
  if not value or not value.goodcloud.bind_goodcloud then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  M.bind_info(value.goodcloud.bind_goodcloud)
end,
                        unbind_goodcloud = function()
  M.unbind()
end,
                        rtty_run = function(value)
  if not value or not value.goodcloud.rtty_run then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("rtty", "run", value.goodcloud.rtty_run)
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local connect_status = ""
  for _ = 1, 10 do
    connect_status = file.readfile("/var/run/rtty", "*l") or ""
    if connect_status ~= "" then
      break
    end
    time.sleep(0.1)
  end
  if connect_status == "Connected" then local status = true or false end
  if connect_status ~= "" then
    t7 = {type = "goodcloud/rtty_login",
            data = {status = status}}
    ubus.call("gl-cloud", "subscribe_events_notify", t7)
  end
end,
                        get_config = function(value)
  local local_access_config = utils.call_rpc("local-access", "get_config")
  if local_access_config == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local goodcloud = {http_port = local_access_config.http_port,
                     https_port = local_access_config.https_port,
                     redirect_https = local_access_config.redirect_https}
  return goodcloud
end}
M.events.goodcloud = {}
M.events.goodcloud.device_unbind = {enable = true,
                                    set_event_config = function(value)
  if value.enable ~= nil then
    M.events.goodcloud.device_unbind.enable = value.enable
  end
  return 0
end,
                                    get_event_data = function(value)
  local c = uci.cursor()
  local username = c:get("gl-cloud", "@cloud[0]", "username") or ""
  local email = c:get("gl-cloud", "@cloud[0]", "email") or ""
  local bindtime = c:get("gl-cloud", "@cloud[0]", "bindtime") or ""
  local info = {username = username,
                email = email,
                bindtime = bindtime}
  return info
end}
return M

