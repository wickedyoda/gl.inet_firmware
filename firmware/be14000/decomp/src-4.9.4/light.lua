-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "light.luac" was compiled with Lua 5.4 --

local log = require("eco.log")
local M = {attributes = {},
           commands = {}}
M.attributes.light = {get_callback = function()
  log.info("light get_callback")
  return {enable = true, brightness = 10}
end,
                      set_callback = function(attr_name, value)
  log.info("light set_callback", attr_name, value)
  return {err_code = 0}
end}
M.commands.light = {onoff = function(value)
  log.info("light onoff command handle")
end}
return M

