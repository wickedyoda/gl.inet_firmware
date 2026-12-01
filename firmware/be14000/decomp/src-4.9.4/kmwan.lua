-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "kmwan.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local log = require("eco.log")
local cjson = require("cjson")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.kmwan = {get_callback = function()
  local res = {}
  local kmwan = {}
  local config = utils.call_rpc("kmwan", "get_config")
  local interfaces_list = config and config.interfaces
  if type(interfaces_list) ~= "table" then
    return nil
  end
  for _, v in ipairs(interfaces_list) do
    kmwan[#kmwan + 1] = {interface = v.interface,
                           metric = v.metric}
  end
  res.interfaces = kmwan
  return res
end,
                      set_callback = function(values)
  if not values or not values.interfaces or (type(values.interfaces) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  values.mode = 0
  log.debug("set kmwan with params: " .. cjson.encode(values))
  local resp = utils.set_rpc("kmwan", "set_config", values)
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.commands.kmwan = {}
M.events.kmwan = {}
return M

