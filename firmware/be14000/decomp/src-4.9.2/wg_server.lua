-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "wg_server.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local log = require("eco.log")
local cjson = require("cjson")
local time = require("eco.time")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
M.attributes.wg_server = {get_callback = function()
  local wg_server = {config = {},
                     options = {},
                     peer_list = {}}
  local config = utils.call_rpc("wg-server", "get_config")
  if not config then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  config.obfuscation = config.obfuscation == 1 and true or false
  wg_server.config = config
  local options = utils.call_rpc("wg-server", "get_setting")
  if not options then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  wg_server.options = options
  return wg_server
end,
                          set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  if values.config then
    values.config.obfuscation = values.config.obfuscation == true and 1 or 0
    local resp = utils.set_rpc("wg-server", "set_config", values.config)
    if resp and resp.err_code and resp.err_code ~= 0 then
      do
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if (not values.options) then
    return 0
  end
  local resp = utils.set_rpc("wg-server", "set_setting", values.options)
  if resp and resp.err_code and resp.err_code ~= 0 then
    do
      return {code = resp.err_code, msg = resp.err_msg}
    end
  end
  return 0
end}
M.commands.wg_server = {generate_key = function()
  local resp = utils.set_rpc("wg-server", "generate_key")
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                        start = function()
  local resp = utils.set_rpc("wg-server", "start")
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
  for _ = 1, 5 do
    time.sleep(1)
    local wg_server_up = ubus.call("network.interface.wgserver", "status") or {}
    wg_server_up = wg_server_up.up or false
    if wg_server_up == true then
      log.info("wg_server status ok")
      return
    end
  end
  return {code = CLOUD_ERR_RPC_CALL_FAIL, msg = "wg_server start failed"}
end,
                        stop = function()
  local resp = utils.set_rpc("wg-server", "stop")
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                        get_peer_list = function()
  local peer_list = utils.call_rpc("wg-server", "get_peer_list")
  if not peer_list then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local status_list = utils.call_rpc("wg-server", "get_status")
  if not status_list then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  for _, peer in ipairs((peer_list.peers or {})) do
    peer.rx_bytes = 0
    peer.tx_bytes = 0
    peer.public_ip = ""
    peer.private_ip = ""
    peer.latest_handshake = 0
    for _, status in ipairs((status_list.peers or {})) do
      if peer.client_ip:match("^[^/]+") == status.private_ip:match("^[^/]+") then
        peer.rx_bytes = status.rx_bytes
        peer.tx_bytes = status.tx_bytes
        peer.public_ip = status.public_ip
        peer.private_ip = status.private_ip
        peer.latest_handshake = status.latest_handshake
        break
      end
    end
  end
  return peer_list
end,
                        add_peers = function(value)
  local peer_list = {}
  if value and value.wg_server and value.wg_server.add_peers and value.wg_server.add_peers.peers then
    if type(value.wg_server.add_peers.peers) ~= "table" then
      return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
    end
  end
  local add_list = value.wg_server.add_peers.peers
  for _, peer in ipairs(add_list) do
    if not peer or not peer.name then
      return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
    end
    local resp = utils.set_rpc("wg-server", "add_peer", peer)
    if not resp then
      return CLOUD_ERR_RPC_CALL_FAIL
    elseif resp then
      if resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
    if not resp.peer_id then
      return CLOUD_ERR_RPC_CALL_FAIL
    end
    local t13 = {}
    t13.peer_id = resp.peer_id
    local generate_peer = utils.call_rpc("wg-server", "generate_peer", t13)
    generate_peer.peer_id = resp.peer_id
    if not generate_peer or (type(generate_peer) ~= "table") then
      return CLOUD_ERR_RPC_CALL_FAIL
    end
    table.insert(peer_list, generate_peer)
  end
  return peer_list
end,
                        generate_peer_list = function(value)
  local peer_list = {}
  if value and value.wg_server and value.wg_server.generate_peer_list and value.wg_server.generate_peer_list.peer_ids then
    if type(value.wg_server.generate_peer_list.peer_ids) ~= "table" then
      return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
    end
  end
  local peer_ids = value.wg_server.generate_peer_list.peer_ids
  for _, peer_id in ipairs(peer_ids) do
    local t12 = {}
    t12.peer_id = peer_id
    local generate_peer = utils.call_rpc("wg-server", "generate_peer", t12)
    if not generate_peer or (type(generate_peer) ~= "table") then
      return CLOUD_ERR_RPC_CALL_FAIL
    end
    generate_peer.peer_id = peer_id
    table.insert(peer_list, generate_peer)
  end
  return peer_list
end,
                        remove_peer = function(value)
  if not value or not value.wg_server or not value.wg_server.remove_peer or (type(value.wg_server.remove_peer) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter1"}
  end
  local remove_peer = value.wg_server.remove_peer
  if remove_peer.all and type(remove_peer.all) == "boolean" then
    local resp = utils.set_rpc("wg-server", "remove_peer", remove_peer)
    if resp and resp.err_code and resp.err_code ~= 0 then
      do
        return {code = resp.err_code, msg = resp.err_msg}
      end
      return
    end
    local peer_ids = remove_peer.peer_ids
    if not peer_ids or (type(peer_ids) ~= "table") then
    end
    do
      return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter2"}
    end
    for _, peer_id in ipairs(peer_ids) do
      local param = {}
      param.peer_id = peer_id
      local resp = utils.set_rpc("wg-server", "remove_peer", param)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
end,
                        set_peer = function(value)
  if not value or not value.wg_server or not value.wg_server.set_peer or (type(value.wg_server.set_peer) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local resp = utils.set_rpc("wg-server", "set_peer", value.wg_server.set_peer)
  if resp and resp.err_code and resp.err_code ~= 0 then
    return {code = resp.err_code, msg = resp.err_msg}
  end
end,
                        get_status = function()
  local resp = utils.call_rpc("wg-server", "get_status")
  if resp then
    return resp
  end
  return nil
end,
                        get_log = function(value)
  local lines = 20
  if value then
    if value.wg_server then
      if value.wg_server.get_log then
        if value.wg_server.get_log.lines then
          lines = value.wg_server.get_log.lines
        end
      end
    end
  end
  log.info("get_log: " .. cjson.encode(value))
  local resp = utils.call_rpc("logread", "get_system_log", {module = "wgserver", lines = lines})
  if resp then
    return resp
  end
  return nil
end,
                        get_available_address_list = function()
  local resp = utils.call_rpc("network", "get_available_address_list")
  if resp then
    return resp
  end
  return nil
end,
                        peer_template = function()
  local template = {}
  template.allowed_ips = "0.0.0.0/0"
  template.mtu = 1420
  template.persistent_keepalive = 25
  template.dns = ""
  local v4_res = {}
  v4_res.config = "glipv6"
  v4_res.section = "globals"
  v4_res.option = "enabled"
  local ipv6_res = ubus.call("uci", "get", t4) or {}
  local ipv6_enabled = ipv6_res.value == "1"
  local dns_val = ""
  local t7 = {}
  t7.config = "wireguard_server"
  t7.section = "main_server"
  t7.option = "address_v4"
  local v4_res = ubus.call("uci", "get", t7) or {}
  local v4_addr = v4_res.value or ""
  if v4_addr ~= "" then
    if not v4_addr:match("^[^/]+") then dns_val = v4_addr end
  end
  if ipv6_enabled then
    local t9 = {}
    t9.config = "wireguard_server"
    t9.section = "main_server"
    t9.option = "address_v6"
    local v6_res = ubus.call("uci", "get", t9) or {}
    local v6_addr = v6_res.value or ""
    if v6_addr ~= "" then
      local v6_ip = v6_addr:match("^[^/]+") or v6_addr
      if dns_val ~= "" then
        dns_val = dns_val .. "," .. v6_ip
      else
        dns_val = v6_ip
      end
    end
  end
  template.dns = dns_val
  if ipv6_enabled then
    template.allowed_ips = "0.0.0.0/0,::/0"
  end
  return template
end}
M.events.wg_server = {}
return M

