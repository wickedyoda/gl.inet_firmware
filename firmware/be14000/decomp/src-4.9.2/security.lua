-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "security.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.security = {get_callback = function()
  local security = {rule_list = {}}
  local rule_lists = utils.call_rpc("firewall", "get_rule_list")
  if not rule_lists then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if rule_lists then
    for _, rule in pairs(rule_lists.res) do
      security.rule_list[#security.rule_list + 1] = rule
    end
  end
  return security
end,
                         set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local delete = {all = true}
  if (not values.rule_list) then
    return t2
  end
  local value = values.rule_list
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
  ubus.send("gl-cloud", {feature = "security"})
  return {code = 0}
end}
M.commands.security = {}
M.events.security = {}
return M

