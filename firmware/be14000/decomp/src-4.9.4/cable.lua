-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "cable.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
M.attributes.cable = {get_callback = function()
  local status = utils.call_rpc("cable", "get_ports_status")
  local config = utils.call_rpc("cable", "get_ports_config")
  if not status or not config then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local config_map = {}
  for _, port in ipairs((config.ports or {})) do
    config_map[port.name] = port
  end
  local ports = {}
  for _, port in ipairs((status.ports or {})) do
    local cfg = config_map[port.name] or {}
    ports[#ports + 1] = {name = port.name,
                           speed = port.speed,
                           duplex = port.duplex,
                           sfp_online = port.sfp_online,
                           silk = cfg.silk,
                           mode = cfg.mode,
                           default_mode = cfg.default_mode}
  end
  return {ports = ports}
end}
M.commands.cable = {}
M.events.cable = {}
return M

