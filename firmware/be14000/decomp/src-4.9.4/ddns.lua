-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "ddns.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.ddns = {get_callback = function()
  local config = utils.call_rpc("ddns", "get_config")
  if config then
    return config
  end
  return nil
end,
                     set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local resp = utils.set_rpc("ddns", "set_config", values)
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.commands.ddns = {}
M.events.ddns = {}
return M

