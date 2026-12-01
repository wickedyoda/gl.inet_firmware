-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "vlan_subnet.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local DISPLAY_TO_KEY = {main = "lan",
                        guest = "guest",
                        iot = "iot"}
local KEY_TO_DISPLAY = {lan = "main",
                        guest = "guest",
                        iot = "iot"}
local leasetime_to_minutes = function(lt)
  if not lt or (lt == "") then
    return nil
  end
  local num, unit = lt:match("^(%d+)([smhd]?)$")
  num = tonumber(num)
  if not num then return nil end
  if unit == "h" then
    return num * 60
  elseif unit == "d" then
    return num * 1440
  elseif unit == "s" then
    return math.floor(num / 60)
  else
    return num
  end
end
local map_subnet_to_lan_fields = function(subnet)
  local result = {}
  result.ip = subnet.ip or ""
  result.netmask = subnet.netmask or ""
  result.ap_isolate = subnet.isolate or false
  result.enabled = subnet.dhcp_enable or false
  result.start = subnet.dhcp_start_ip or ""
  result["end"] = subnet.dhcp_end_ip or ""
  result.lease_time = leasetime_to_minutes(subnet.leasetime)
  result.gateway = subnet.gateway or ""
  result.dns = subnet.dns or {}
  result.lpr = subnet.lpr or {}
  result.wan_access_mode = subnet.wan_access_mode or 0
  return result
end
local build_set_params = function(display_name, value)
  local params = {display_name = display_name}
  if value.ip ~= nil then
    params.ip = value.ip
  end
  if value.netmask ~= nil then
    params.netmask = value.netmask
  end
  if value.ap_isolate ~= nil then
    params.isolate = value.ap_isolate
  end
  if value.enabled ~= nil then
    params.dhcp_enable = value.enabled
  end
  if value.start ~= nil then
    params.dhcp_start_ip = value.start
  end
  if value["end"] ~= nil then
    params.dhcp_end_ip = value["end"]
  end
  if value.lease_time ~= nil then
    params.leasetime = tostring(value.lease_time) .. "m"
  end
  if value.gateway ~= nil then
    params.gateway = value.gateway
  end
  if value.dns ~= nil then
    params.dns = value.dns
  end
  if value.lpr ~= nil then
    params.lpr = value.lpr
  end
  if value.wan_access_mode ~= nil then
    params.wan_access_mode = value.wan_access_mode
  end
  return params
end
M.attributes.lan = {get_callback = function()
  local lan = {lan = {},
               guest = {},
               iot = {}}
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local subnets_resp = utils.call_rpc("vlan_subnet", "get_subnets")
  local static_bind_resp = utils.call_rpc("vlan_subnet", "get_static_bind_list")
  if not subnets_resp then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local subnets = subnets_resp.subnets or subnets_resp
  if type(subnets) == "table" then
    for _, subnet in ipairs(subnets) do
      local key = DISPLAY_TO_KEY[subnet.display_name]
      if key and lan[key] then
        lan[key] = map_subnet_to_lan_fields(subnet)
      end
    end
  end
  if static_bind_resp and static_bind_resp.static_bind_list then
    lan.static_bind_list = static_bind_resp.static_bind_list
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
  for key, display_name in pairs(KEY_TO_DISPLAY) do
    if values[key] and type(values[key]) == "table" then
      local params = build_set_params(display_name, values[key])
      local resp = utils.set_rpc("vlan_subnet", "set_fixed_subnet", params)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if (not values.static_bind_list) then
    return t2
  end
  local t5 = {}
  t5.mode = 1
  local remove_resp = utils.set_rpc("vlan_subnet", "remove_static_bind", t5)
  if remove_resp and remove_resp.err_code and remove_resp.err_code ~= 0 then
    return {code = remove_resp.err_code, msg = remove_resp.err_msg}
  end
  for _, bind in pairs(values.static_bind_list) do
    local add_resp = utils.set_rpc("vlan_subnet", "add_static_bind", bind)
    if add_resp and add_resp.err_code and add_resp.err_code ~= 0 then
      return {code = add_resp.err_code, msg = add_resp.err_msg}
    end
  end
  ubus.send("gl-cloud", {feature = "lan"})
  return {code = 0}
end}
M.commands.lan = {add_static_bind = function(value)
  if not value or not value.lan or not value.lan.add_static_bind then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("vlan_subnet", "add_static_bind", value.lan.add_static_bind)
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                  remove_static_bind = function(value)
  if not value or not value.lan or not value.lan.remove_static_bind then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local params = value.lan.remove_static_bind
  if not params.mode then
    params.mode = 0
  end
  local resp = utils.set_rpc("vlan_subnet", "remove_static_bind", params)
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.events.lan = {}
return M

