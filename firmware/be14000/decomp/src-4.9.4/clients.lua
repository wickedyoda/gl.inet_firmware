-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "clients.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.clients = {get_callback = function()
  local clients = {}
  local client_list = utils.call_rpc("clients", "get_list")
  local black_white_list = utils.call_rpc("black_white_list", "get_config")
  if not client_list or not black_white_list then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if client_list then
    for _, client in pairs(client_list.clients) do
      if client.iface then
        client.ifname = client.iface
        client.iface = nil
      end
      clients[#clients + 1] = client
    end
  end
  return {clients = clients, black_white_list = black_white_list}
end}
M.commands.clients = {set_black_list = function(value)
  if not value or not value.clients or not value.clients.set_black_list then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local black_white_list = utils.call_rpc("black_white_list", "get_config")
  if black_white_list then
    if black_white_list.mode ~= value.clients.set_black_list.mode then
      if value.clients.set_black_list.mode == "black" and black_white_list.black_mac then
        for _, mac in pairs(black_white_list.black_mac) do
          value.clients.set_black_list.mac[#value.clients.set_black_list.mac + 1] = mac
        end
      else
        if value.clients.set_black_list.mode == "white" and black_white_list.white_mac then
          for _, mac in pairs(black_white_list.white_mac) do
            value.clients.set_black_list.mac[#value.clients.set_black_list.mac + 1] = mac
          end
        end
      end
    end
  end
  local resp = utils.call_rpc("black_white_list", "set_config", value.clients.set_black_list)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                      set_single_mac = function(value)
  if not value or not value.clients.set_single_mac then
    return CLOUD_ERR_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("black_white_list", "set_single_mac", value.clients.set_single_mac)
  if resp and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end}
M.events.clients = {}
return M

