-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "ota.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.commands.ota = {upgrade = function(value)
  if not value or not value.ota.upgrade or not value.ota.upgrade.fileInfo or not value.ota.upgrade.fileInfo.url or not value.ota.upgrade.fileInfo.sha256 or not value.ota.upgrade.id or not value.ota.upgrade.fileInfo.size then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local config = {}
  config.id = value.ota.upgrade.id
  config.url = value.ota.upgrade.fileInfo.url
  config.sha256 = value.ota.upgrade.fileInfo.sha256
  config.size = value.ota.upgrade.fileInfo.size
  config.keep_config = true
  config.keep_package = true
  local resp = utils.set_rpc("upgrade", "upgrade_online", config)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                  upgrade_cellular = function()
  local resp = utils.set_rpc("upgrade", "upgrade_cellular_online")
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.events.ota = {}
M.events.ota.upgrade_status_changed = {enable = true,
                                       set_event_config = function(value)
  if value.enable ~= nil then
    M.events.ota.upgrade_status_changed.enable = value.enable
  end
  return 0
end,
                                       get_event_data = function(value)
  local config = {upgrade_status_changed = value}
  return config
end}
return M

