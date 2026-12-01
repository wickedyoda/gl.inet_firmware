-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "tethering.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local file = require("eco.file")
local M = {attributes = {},
           commands = {},
           events = {}}
local ERROR_CODE_INVALID_PARAMETER = 7
local ERROR_CODE_RPC_ERROR = 10
local IPV4_ONLY = 0
local IPV6_ONLY = 1
local IPV4_AND_IPV6 = 2
local ONLINE = 0
local OFFLINE = 1
M.attributes.tethering = {get_callback = function()
  local firewall_type = file.readfile("/etc/firmware_type", "*l") or ""
  if firewall_type == "2b" then
    return nil
  end
  local status_v4, status_v6
  local tethering_status = utils.call_rpc("tethering", "get_status")
  local tethering_config = utils.call_rpc("tethering", "get_config")
  if not tethering_status or (type(tethering_status) ~= "table") or not tethering_config or (type(tethering_config) ~= "table") then
    return ERROR_CODE_RPC_ERROR
  end
  local tethering = {}
  tethering.status = tethering_status.status
  tethering.ipv4 = tethering_status.ipv4
  tethering.ipv6 = tethering_status.ipv6
  tethering.devices = tethering_status.devices
  tethering.ttl = tethering_config.ttl
  tethering.hl = tethering_config.ttl_ipv6
  tethering.mtu = tethering_config.mtu
  local tethering_online = utils.call_rpc("kmwan", "get_config")
  local tethering_online_status = utils.call_rpc("kmwan", "get_status")
  local tethering_up = ubus.call("network.interface.tethering", "status") or {}
  tethering_up = tethering_up.up or false
  local tethering6_up = ubus.call("network.interface.tethering6", "status") or {}
  tethering6_up = tethering6_up.up or false
  if not tethering_online or not tethering_online_status then
    return ERROR_CODE_RPC_ERROR
  end
  if tethering_online_status.interfaces then
    for _, online in ipairs(tethering_online_status.interfaces) do
      if online.interface == "tethering" then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if tethering_online.interfaces then
    for _, mode in ipairs(tethering_online.interfaces) do
      if mode.interface == "tethering" then
        if mode.enable_check == true then
          if mode.track_proto == IPV4_ONLY then
            tethering.online = status_v4 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV6_ONLY then
            tethering.online = status_v6 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV4_AND_IPV6 then
            tethering.online = (status_v4 == ONLINE and status_v6 == ONLINE) and ONLINE or OFFLINE
          end
        elseif tethering_up ~= true then
        else
          tethering.online = ONLINE
        end
      end
    end
    if tethering_up == false and tethering6_up == false then
      tethering.online = ""
    end
  end
  return tethering
end}
M.commands.tethering = {set_connect = function(value)
  if not value or not value.tethering.set_connect then
    return ERROR_CODE_INVALID_PARAMETER
  end
  if value.tethering.set_connect.hl ~= nil then
    value.tethering.set_connect.ttl_ipv6 = value.tethering.set_connect.hl
    value.tethering.set_connect.hl = nil
  end
  local resp = utils.call_rpc("tethering", "set_connect", value.tethering.set_connect)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                        disconnect = function()
  local resp = utils.call_rpc("tethering", "disconnect")
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end}
M.events.tethering = {}
return M

