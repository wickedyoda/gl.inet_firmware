-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "repeater.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local IPV4_ONLY = 0
local IPV6_ONLY = 1
local IPV4_AND_IPV6 = 2
local ONLINE = 0
local OFFLINE = 1
local single_band = function()
  local resp = utils.call_rpc("wifi", "get_config")
  if not resp or (type(resp.res) ~= "table") then
    return false
  end
  return #resp.res == 1
end
M.attributes.repeater = {get_callback = function()
  local repeater = {}
  repeater.options = {}
  repeater.config = {}
  local status_v4, status_v6
  local repeater_status = utils.call_rpc("repeater", "get_status")
  local repeater_config = utils.call_rpc("repeater", "get_config")
  if not repeater_status or not repeater_config then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if repeater_status then
    repeater.status = repeater_status.state or ""
    repeater.band = repeater_status.band or ""
    repeater.fail_type = repeater_status.fail_type or ""
    repeater.signal = repeater_status.signal or ""
    repeater.eap = repeater_status.eap
    repeater.device = repeater_status.device or ""
    if repeater_status.bssid then
      repeater.bssid = string.upper(repeater_status.bssid)
    end
    repeater.channel = repeater_status.channel or ""
    repeater.portal = repeater_status.portal
    repeater.portal_url = repeater_status.portal_url or ""
    repeater.bare_mode = repeater_status.bare_mode
    if repeater_status.config then
      repeater.ssid = repeater_status.config.ssid or ""
      repeater.config.identity = repeater_status.config.identity or ""
      repeater.config.key = repeater_status.config.key or ""
      repeater.config.is_remember = repeater_status.config.remember
      repeater.config.lock_bssid = repeater_status.config.bssid or ""
      repeater.config.manual = repeater_status.config.manual
      repeater.protocol = repeater_status.config.protocol or ""
      repeater.config.portal = repeater_status.config.portal or ""
      repeater.config.disguise = repeater_status.config.disguise
      repeater.config.ttl = repeater_status.config.ttl or ""
      repeater.config.hl = repeater_status.config.ttl_ipv6 or ""
      repeater.config.mtu = repeater_status.config.mtu or ""
      if repeater_status.config.macaddr then
        repeater.config.mode = repeater_status.config.macaddr.mode or ""
        repeater.config.macaddr = repeater_status.config.macaddr.macaddr or ""
        repeater.config.update = repeater_status.config.macaddr.update or ""
        repeater.config.period = repeater_status.config.macaddr.period or ""
      end
      repeater.config.auto_portal = repeater_status.config.auto_portal
    end
    repeater.ipv4 = repeater_status.ipv4 or ""
    repeater.ipv6 = repeater_status.ipv6 or ""
  end
  if repeater_config then
    repeater.options.dfs_support = repeater_config.dfs_support
    if repeater_config.auto ~= nil then
      repeater.options.is_auto = repeater_config.auto
      repeater_config.auto = nil
    end
    repeater.options.lock_band = repeater_config.lock_band
    if single_band() then
      repeater.options.lock_band = nil
    elseif repeater.options.lock_band == nil then
      repeater.options.lock_band = "auto"
    end
    local repeater_online_status = repeater_config.macaddr or ""
    repeater.options.macaddr = repeater_online_status
  end
  local repeater_online = utils.call_rpc("kmwan", "get_config")
  repeater_online_status = utils.call_rpc("kmwan", "get_status")
  local repeater_up = ubus.call("network.interface.wwan", "status") or {}
  repeater_up = repeater_up.up or false
  local repeater6_up = ubus.call("network.interface.wwan6", "status") or {}
  repeater6_up = repeater6_up.up or false
  if not repeater_online or not repeater_online_status then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if repeater_online_status.interfaces then
    for _, online in ipairs(repeater_online_status.interfaces) do
      if online.interface == "wwan" then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if repeater_online.interfaces then
    for _, mode in ipairs(repeater_online.interfaces) do
      if mode.interface == "wwan" then
        if mode.enable_check == true then
          if mode.track_proto == IPV4_ONLY then
            repeater.online = status_v4 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV6_ONLY then
            repeater.online = status_v6 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV4_AND_IPV6 then
            repeater.online = (status_v4 == ONLINE and status_v6 == ONLINE) and ONLINE or OFFLINE
          end
        elseif repeater_up ~= true then
        else
          repeater.online = ONLINE
        end
      end
    end
    if repeater_up == false and repeater6_up == false then
      repeater.online = ""
    end
  end
  return repeater
end,
                         set_callback = function(values)
  if (not values.options) then
    return t1
  end
  local value = values.options
  if value.is_auto ~= nil then
    value.auto = value.is_auto
    value.is_auto = nil
  end
  if value.lock_band == "auto" then
    value.lock_band = nil
  end
  local resp = utils.set_rpc("repeater", "set_config", value)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
  ubus.send("gl-cloud", {feature = "repeater"})
  return {code = 0}
end}
M.commands.repeater = {scan = function()
  local resp = utils.call_rpc("repeater", "scan")
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                       get_saved_ap_list = function()
  local resp = utils.call_rpc("repeater", "get_saved_ap_list")
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                       connect = function(value)
  if not value or not value.repeater.connect then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  if value.repeater.connect.remember ~= nil then
    value.repeater.connect.is_remember = value.repeater.connect.remember
    value.repeater.connect.remember = nil
  end
  local resp = utils.call_rpc("repeater", "connect", value.repeater.connect)
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                       disconnect = function()
  local resp = utils.call_rpc("repeater", "disconnect")
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end}
M.events.repeater = {}
return M

