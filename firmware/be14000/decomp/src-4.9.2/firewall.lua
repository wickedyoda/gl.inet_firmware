-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "firewall.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.firewall = {get_callback = function()
  local firewall = {rule_list = {},
                    port_forward_list = {},
                    dmz = {}}
  local network_is_router = utils.network_mode_is_router()
  local dmz_config
  local rule_lists = utils.call_rpc("firewall", "get_rule_list")
  local port_forward_lists
  if network_is_router then
    dmz_config = utils.call_rpc("firewall", "get_dmz")
    port_forward_lists = utils.call_rpc("firewall", "get_port_forward_list")
  end
  if not dmz_config or not rule_lists or not port_forward_lists then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if dmz_config then
    firewall.dmz = dmz_config
  end
  if port_forward_lists then
    for _, port in pairs(port_forward_lists.res) do
      firewall.port_forward_list[#firewall.port_forward_list + 1] = port
    end
  end
  if rule_lists then
    for _, rule in pairs(rule_lists.res) do
      firewall.rule_list[#firewall.rule_list + 1] = rule
    end
  end
  return firewall
end,
                         set_callback = function(attr_name, value)
  if not value then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "Invalid parameter"}
  end
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false and attr_name == "dmz" or attr_name == "port_forward_list" then
    return 0
  end
  local delete = {all = true}
  if attr_name == "dmz" then
    local dmz_resp = utils.set_rpc("firewall", "set_dmz", value)
    if dmz_resp and dmz_resp.err_code ~= 0 then
      do
        return {code = dmz_resp.err_code, msg = dmz_resp.err_msg}
      end
    end
    do
      do
      end
    end
    ubus.send("gl-cloud", {feature = "firewall"})
    return {code = 0}
  elseif attr_name == "port_forward_list" then
    local remove_resp = utils.set_rpc("firewall", "remove_port_forward", delete)
    if remove_resp and remove_resp.err_code ~= 0 then
      return {code = remove_resp.err_code, msg = remove_resp.err_msg}
    end
    for _, port in pairs(value) do
      local port_resp = utils.set_rpc("firewall", "add_port_forward", port)
      if port_resp and port_resp.err_code ~= 0 then
        return {code = port_resp.err_code, msg = port_resp.err_msg}
      end
    end
  end
  local rule_resp = utils.set_rpc("firewall", "remove_rule", delete)
  if rule_resp and rule_resp.err_code ~= 0 then
    return {code = rule_resp.err_code, msg = rule_resp.err_msg}
  end
  for _, rule in pairs(value) do
    rule.src = "wan"
    rule.target = "ACCEPT"
    local add_resp = utils.set_rpc("firewall", "add_rule", rule)
    if add_resp and add_resp.err_code ~= 0 then
      return {code = add_resp.err_code, msg = add_resp.err_msg}
    end
  end
end}
M.commands.firewall = {add_port_forward = function(value)
  if not value or value.firewall.add_port_forward then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("firewall", "add_port_forward", value.firewall.add_port_forward)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                       set_port_forward = function(value)
  if not value or not value.firewall.set_port_forward then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("firewall", "set_port_forward", value.firewall.set_port_forward)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                       remove_port_forward = function(value)
  if not value or value.firewall.remove_port_forward then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("firewall", "remove_port_forward", value.firewall.remove_port_forward)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                       add_rule = function(value)
  if not value or not value.firewall.add_rule then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.set_rpc("firewall", "add_rule", value.firewall.add_rule)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                       set_rule = function(value)
  if not value or not value.firewall.set_rule then
    return value.firewall.set_rule
  end
  local resp = utils.set_rpc("firewall", "set_rule", value.firewall.set_rule)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                       remove_rule = function(value)
  if not value or not value.firewall.remove_rule then
    return value.firewall.remove_rule
  end
  local resp = utils.set_rpc("firewall", "remove_rule", value.firewall.remove_rule)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.events.firewall = {}
M.events.firewall.firewall_status_changed = {enable = true,
                                             set_events_config = function(value)
  if value.enable ~= nil then
    M.events.firewall.firewall_status_changed.enable = value.enable
  end
  return 0
end,
                                             get_events_data = function(value)
  return value
end}
return M

