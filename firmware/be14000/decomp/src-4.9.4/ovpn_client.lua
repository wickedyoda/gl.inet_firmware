-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "ovpn_client.luac" was compiled with Lua 5.4 --

local uci = require("uci")
local utils = require("cloud.utils")
local file = require("eco.file")
local sys = require("eco.sys")
local M = {get_group_id = function()
  local c = uci.cursor()
  local ovpnclient_table = {}
  local ovpnclient = sys.sh("uci show ovpnclient | grep @providers")
  for line in ovpnclient:gmatch("[^\r\n]+") do
    ovpnclient_table[#ovpnclient_table + 1] = line
  end
  for _, v in pairs(ovpnclient_table) do
    local provider_number = v:match("ovpnclient.@providers%[(%d+)%].provider='FromCloud'")
    if provider_number then
      provider_number = tonumber(provider_number)
      local ovpnclient_groupid = c:get("ovpnclient", "@providers[" .. provider_number .. "]", "group_id")
      return ovpnclient_groupid
    end
  end
end,
           attributes = {},
           commands = {},
           events = {}}
local ERROR_CODE_INVALID_PARAMETER = 7
local ERROR_CODE_RPC_ERROR = 10
M.attributes.ovpn_client = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local config = {}
  config.clients = {}
  local resp = utils.call_rpc("ovpn-client", "get_all_config_list")
  if not resp and (type(resp) ~= "table") then
    return ERROR_CODE_RPC_ERROR
  end
  for _, groups in pairs(resp.config_list) do
    if groups.group_name == "FromCloud" then
      for _, group in pairs(groups.clients) do
        if group.ca ~= nil then
          group.ca_cert = group.ca
          group.ca = nil
        end
        if group.proto ~= nil then
          group.protocol = group.proto
          group.proto = nil
        end
        if group.random ~= nil then
          group.is_random = group.random
          group.random = nil
        end
        if group.hmac ~= nil then
          group.hmac_enabled = group.hmac
          group.hmac = nil
        end
        if group.ta ~= nil then
          group.tls_key = group.ta
          group.ta = nil
        end
        config.clients[#config.clients + 1] = group
      end
      config = groups
    end
  end
  return config
end}
M.commands.ovpn_client = {upload_config = function(value)
  if not value.ovpn_client or not value.ovpn_client.upload_config then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local url = value.ovpn_client.upload_config.url
  local filename = ""
  if url and type(url) == "string" then
    filename = url:match(".+/(.+)")
  end
  local file_path = "/tmp/ovpn_upload/"
  if not file.access(file_path) then
    sys.sh("mkdir -p /tmp/ovpn_upload")
  end
  file_path = "/tmp/ovpn_upload/" .. filename
  local params = {filename = filename,
                  group_id = ovpnclient_groupid}
  if utils.file_download(url, file_path) ~= 0 then
    return ERROR_CODE_RPC_ERROR
  end
  local check_result = utils.call_rpc("ovpn-client", "check_config", params)
  for _, pass_config in pairs(check_result.passed) do
    if pass_config == filename then
      local t15 = {}
      t15.group_id = ovpnclient_groupid
      local resp = utils.call_rpc("ovpn-client", "confirm_config", t15)
      if resp == nil then
        return ERROR_CODE_RPC_ERROR
      end
    end
  end
end,
                          set_group = function(value)
  if not value.ovpn_client or not value.ovpn_client.set_group then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local params = value.ovpn_client.set_group
  if not params and (type(params) ~= "table") then
    return ERROR_CODE_INVALID_PARAMETER
  end
  params.group_id = ovpnclient_groupid
  params.group_name = "FromCloud"
  local resp = utils.call_rpc("ovpn-client", "set_group", params)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
  params = {group_id = ovpnclient_groupid}
  resp = utils.call_rpc("ovpn-client", "confirm_config", params)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                          start = function(value)
  if not value or not value.ovpn_client.start then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("ovpn-client", "start", value.ovpn_client.start)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                          stop = function()
  local resp = utils.call_rpc("ovpn-client", "stop")
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                          remove_config = function(value)
  if not value or not value.ovpn_client.remove_config then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("ovpn-client", "remove_config", value.ovpn_client.remove_config)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end}
M.events.ovpn_client = {}
return M

