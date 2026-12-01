-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "wg_client.luac" was compiled with Lua 5.4 --

local uci = require("uci")
local utils = require("cloud.utils")
local file = require("eco.file")
local sys = require("eco.sys")
local M = {attributes = {},
           commands = {},
           events = {}}
local ERROR_CODE_INVALID_PARAMETER = 7
local ERROR_CODE_RPC_ERROR = 10
M.attributes.wg_client = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local config = {}
  config.peers = {}
  local resp = utils.call_rpc("wg-client", "get_all_config_list")
  if not resp and (type(resp) ~= "table") then
    return ERROR_CODE_RPC_ERROR
  end
  for _, groups in pairs(resp.config_list) do
    if groups.group_name == "FromCloud" then
      for _, group in pairs(groups.peers) do
        if group.address_v4 ~= nil then
          group.ip = group.address_v4
          group.address_v4 = nil
        end
        if group.address_v6 ~= nil then
          group.ip6 = group.address_v6
          group.address_v6 = nil
        end
        if group.ip6_enable ~= nil then
          group.ip6_enabled = group.ip6_enable
          group.ip6_enable = nil
        end
        if group.presharedkey_enable ~= nil then
          config.presharedkey_enabled = config.presharedkey_enable
          config.presharedkey_enable = nil
        end
        config.peers[#config.peers + 1] = group
      end
      config = groups
    end
  end
  return config
end}
M.commands.wg_client = {upload_config = function(value)
  local filename
  if not value.wg_client.upload_config.url then return end
  local url = value.wg_client.upload_config.url
  if url and type(url) == "string" then
    filename = url:match(".+/(.+)")
  end
  local file_path = "/tmp/wg_upload/"
  if not file.access(file_path) then
    sys.sh("mkdir -p /tmp/wg_upload")
  end
  file_path = "/tmp/wg_upload/" .. filename
  local params = {filename = filename,
                  group_id = wgclient_groupid}
  if utils.file_download(url, file_path) ~= 0 then
    return ERROR_CODE_RPC_ERROR
  end
  local check_result = utils.call_rpc("wg-client", "check_config", params)
  for _, pass_config in pairs(check_result.passed) do
    if pass_config == filename then
      local t15 = {}
      t15.group_id = wgclient_groupid
      local resp = utils.call_rpc("wg-client", "confirm_config", t15)
      if resp == nil then
        return ERROR_CODE_RPC_ERROR
      end
    end
  end
end,
                        start = function(value)
  if not value or not value.wg_client.start then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("wg-client", "start", value.wg_client.start)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                        stop = function()
  local resp = utils.call_rpc("wg-client", "stop")
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                        remove_config = function(value)
  if not value or not value.wg_client.remove_config then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("wg-client", "remove_config", value.wg_client.remove_config)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end}
M.events.wg_client = {}
return M

