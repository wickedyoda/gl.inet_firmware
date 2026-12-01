-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "lan.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.lan = {get_callback = function()
  local lan = {lan = {},
               guest = {},
               iot = {}}
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local lan_config = utils.call_rpc("lan", "get_config_list")
  local static_bind_list = utils.call_rpc("lan", "get_static_bind_list")
  if not lan_config or not static_bind_list then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if lan_config then
    for _, config in ipairs(lan_config.interfaces) do
      if config.interface == "lan" then
        lan.lan = config
      elseif config.interface == "guest" then
        lan.guest = config
      elseif config.interface == "iot" then
        lan.iot = config
      end
    end
  end
  if lan.lan then
    if lan.lan.enable ~= nil then
      if lan.lan.enable == 1 then
        lan.lan.enable = true
      else
        lan.lan.enable = false
      end
      lan.lan.enabled = lan.lan.enable
      lan.lan.enable = nil
    end
    if lan.lan.interface ~= nil then
      lan.lan.ifname = lan.lan.interface
      lan.lan.interface = nil
    end
    if lan.lan.ap_isolate ~= nil then
      if lan.lan.ap_isolate == 1 then
        lan.lan.ap_isolate = true
      else
        lan.lan.ap_isolate = false
      end
    end
    if lan.lan.leasetime ~= nil then
      do
        local time = lan.lan.leasetime:match("h")
        if time == "h" then
          lan.lan.lease_time = lan.lan.leasetime:match("%d+") * 60
        else
          lan.lan.lease_time = lan.lan.leasetime:match("%d+")
        end
        lan.lan.leasetime = nil
      end
    end
  end
  if lan.guest then
    if lan.guest.enable ~= nil then
      if lan.guest.enable == 1 then
        lan.guest.enable = true
      else
        lan.guest.enable = false
      end
      lan.guest.enabled = lan.guest.enable
      lan.guest.enable = nil
    end
    if lan.guest.interface ~= nil then
      lan.guest.ifname = lan.guest.interface
      lan.guest.interface = nil
    end
    if lan.guest.ap_isolate ~= nil then
      if lan.guest.ap_isolate == 1 then
        lan.guest.ap_isolate = true
      else
        lan.guest.ap_isolate = false
      end
    end
    if lan.guest.leasetime ~= nil then
      do
        local time = lan.guest.leasetime:match("h")
        if time == "h" then
          lan.guest.lease_time = lan.guest.leasetime:match("%d+") * 60
        else
          lan.guest.lease_time = lan.guest.leasetime:match("%d+")
        end
        lan.guest.leasetime = nil
      end
    end
  end
  if lan.iot then
    if lan.iot.enable ~= nil then
      if lan.iot.enable == 1 then
        lan.iot.enable = true
      else
        lan.iot.enable = false
      end
      lan.iot.enabled = lan.iot.enable
      lan.iot.enable = nil
    end
    if lan.iot.interface ~= nil then
      lan.iot.ifname = lan.iot.interface
      lan.iot.interface = nil
    end
    if lan.iot.ap_isolate ~= nil then
      if lan.iot.ap_isolate == 1 then
        lan.iot.ap_isolate = true
      else
        lan.iot.ap_isolate = false
      end
    end
    if lan.iot.leasetime ~= nil then
      do
        local time = lan.iot.leasetime:match("h")
        if time == "h" then
          lan.iot.lease_time = lan.iot.leasetime:match("%d+") * 60
        else
          lan.iot.lease_time = lan.iot.leasetime:match("%d+")
        end
        lan.iot.leasetime = nil
      end
    end
  end
  if static_bind_list then
    lan.static_bind_list = static_bind_list.static_bind_list
  end
  return lan
end,
                    set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "network mode is not router"}
  end
  local delete = {mode = 1}
  if values.lan then
    do
      local value = values.lan
      if value.enabled ~= nil then
        if value.enabled == true then
          value.enabled = 1
        else
          value.enabled = 0
        end
        value.enable = value.enabled
        value.enabled = nil
      end
      if value.lease_time ~= nil then
        value.leasetime = value.lease_time .. "m"
        value.lease_time = nil
      end
      if value.ap_isolate ~= nil then
        if value.ap_isolate == true then
          value.ap_isolate = 1
        else
          value.ap_isolate = 0
        end
      end
      value.interface = "lan"
      local resp = utils.set_rpc("lan", "set_config", value)
      if resp and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.guest then
    do
      local value = values.guest
      if value.enabled ~= nil then
        if value.enabled == true then
          value.enabled = 1
        else
          value.enabled = 0
        end
        value.enable = value.enabled
        value.enabled = nil
      end
      if value.lease_time ~= nil then
        value.leasetime = value.lease_time .. "m"
        value.lease_time = nil
      end
      if value.ap_isolate ~= nil then
        if value.ap_isolate == true then
          value.ap_isolate = 1
        else
          value.ap_isolate = 0
        end
      end
      value.interface = "guest"
      local resp = utils.set_rpc("lan", "set_config", value)
      if resp and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.iot then
    do
      local value = values.iot
      if value.enabled ~= nil then
        if value.enabled == true then
          value.enabled = 1
        else
          value.enabled = 0
        end
        value.enable = value.enabled
        value.enabled = nil
      end
      if value.lease_time ~= nil then
        value.leasetime = value.lease_time .. "m"
        value.lease_time = nil
      end
      if value.ap_isolate ~= nil then
        if value.ap_isolate == true then
          value.ap_isolate = 1
        else
          value.ap_isolate = 0
        end
      end
      value.interface = "iot"
      local resp = utils.set_rpc("lan", "set_config", value)
      if resp and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if (not values.static_bind_list) then
    return t3
  end
  local value = values.static_bind_list
  local remove_resp = utils.set_rpc("lan", "remove_static_bind", delete)
  if remove_resp and remove_resp.err_code ~= 0 then
    do
      return {code = remove_resp.err_code, msg = remove_resp.err_msg}
    end
    for _, bind in pairs(value) do
      local add_resp = utils.set_rpc("lan", "add_static_bind", bind)
      if add_resp and add_resp.err_code ~= 0 then
        return {code = add_resp.err_code, msg = add_resp.err_msg}
      end
    end
  end
  ubus.send("gl-cloud", {feature = "lan"})
  return {code = 0}
end}
M.commands.lan = {add_static_bind = function(value)
  if not value or value.lan.add_static_bind then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("lan", "add_static_bind", value.lan.add_static_bind)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                  remove_static_bind = function(value)
  if not value or not value.lan.remove_static_bind then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("lan", "remove_static_bind", value.lan.remove_static_bind)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.events.lan = {}
return M

