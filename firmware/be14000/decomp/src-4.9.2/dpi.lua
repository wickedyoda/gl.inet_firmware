-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "dpi.luac" was compiled with Lua 5.4 --

local ubus = require("eco.ubus")
local utils = require("cloud.utils")
local uci = require("uci")
local cjson = require("cjson")
local base64 = require("eco.encoding.base64")
local cloud = require("gl.cloud")
local M = {attributes = {},
           commands = {},
           events = {}}
M.attributes.dpi = {get_callback = function()
  local res = {}
  local c = uci.cursor()
  res.flow_statistics_enable = c:get("gl_dpi_flow_statistics", "global", "enable") == "1"
  res.content_protection_enable = c:get("gl_dpi_content_protection", "content_protection", "enabled") == "1"
  return res
end,
                    set_callback = function() end}
M.commands.dpi = {get_flow_statistics = function(values)
  local data = {}
  data.compress = false
  local resp = {}
  data.result = resp
  if not values or not values.dpi or not values.dpi.get_flow_statistics or (type(values.dpi.get_flow_statistics) ~= "table") then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("flow_statistics", "get_flow_statistics", values.dpi.get_flow_statistics)
  if (not resp) then
    return nil
  end
  if string.len(cjson.encode(resp)) <= THERSHOLD_THLEN then
    return data
  end
  data.compress = true
  local json_str = cjson.encode(resp)
  if json_str and comp and base64_str then
    data.result = base64_str
    return data
  end
  do return nil end
  return nil
end,
                  get_top_app_flow_statistics = function(values)
  if not values or not values.dpi or not values.dpi.get_top_app_flow_statistics or (type(values.dpi.get_top_app_flow_statistics) ~= "table") then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("flow_statistics", "get_top_app_flow_statistics", values.dpi.get_top_app_flow_statistics)
  if resp then
    return resp
  end
  return nil
end,
                  get_app_flow_statistics = function(values)
  if not values or not values.dpi or not values.dpi.get_app_flow_statistics or (type(values.dpi.get_app_flow_statistics) ~= "table") then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("flow_statistics", "get_app_flow_statistics", values.dpi.get_app_flow_statistics)
  if resp then
    return resp
  end
  return nil
end,
                  clear_statistics = function()
  local resp = utils.call_rpc("flow_statistics", "clear_statistics")
  if resp == nil then
    return nil
  end
end,
                  mod_app_content_protection = function(values)
  if not values or not values.dpi or not values.dpi.mod_app_content_protection or (type(values.dpi.mod_app_content_protection) ~= "table") then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("dpi", "mod_app_content_protection", values.dpi.mod_app_content_protection)
  if resp == nil then
    return nil
  end
end,
                  update_features = function()
  local resp = ubus.call("gl-dpi", "set_lib_upgrade")
  if resp == nil then
    return nil
  end
end,
                  flow_statistics_enable = function()
  local info = ubus.call("gl-dpi", "get_dpi_status")
  if info and info.status == "0" then
    t4 = {enable = true}
    if utils.call_rpc("dpi", "enable_dpi_base_service", t4) == nil then
      return nil
    end
  end
  if utils.call_rpc("flow_statistics", "set_statistics_rule", {enable = true}) == nil then
    return nil
  end
end}
M.events.dpi = {}
return M

