-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "port_forward.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.port_forward = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local port_forward = {}
  port_forward.port_forward_list = {}
  port_forward.dmz = {}
  local dmz_config = utils.call_rpc("firewall", "get_dmz")
  local port_forward_lists = utils.call_rpc("firewall", "get_port_forward_list")
  if not dmz_config or not port_forward_lists then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if dmz_config then
    port_forward.dmz = dmz_config
  end
  if port_forward_lists then
    for _, port in pairs(port_forward_lists.res) do
      port_forward.port_forward_list[#port_forward.port_forward_list + 1] = port
    end
  end
  return port_forward
end,
                             set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "network mode is not router"}
  end
  local delete = {all = true}
  if values.dmz then
    local value = values.dmz
    local dmz_resp = utils.set_rpc("firewall", "set_dmz", value)
    if dmz_resp and dmz_resp.err_code ~= 0 then
      do
        return {code = dmz_resp.err_code, msg = dmz_resp.err_msg}
      end
    end
  end
  if (not values.port_forward_list) then
    return t3
  end
  local value = values.port_forward_list
  local port_resp = utils.set_rpc("firewall", "remove_port_forward", delete)
  if port_resp and port_resp.err_code ~= 0 then
    do
      return {code = port_resp.err_code, msg = port_resp.err_msg}
    end
    for _, port in pairs(value) do
      local add_resp = utils.set_rpc("firewall", "add_port_forward", port)
      if add_resp and add_resp.err_code ~= 0 then
        return {code = add_resp.err_code, msg = add_resp.err_msg}
      end
    end
  end
  ubus.send("gl-cloud", {feature = "port_forward"})
  return {code = 0}
end}
M.commands.port_forward = {}
M.events.port_forward = {}
return M

