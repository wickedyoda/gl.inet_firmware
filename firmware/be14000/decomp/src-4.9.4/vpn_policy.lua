-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "vpn_policy.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
M.attributes.vpn_policy = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  local ovpn_client_status = {}
  local wg_client_status = {}
  local ovpn_server_status = {}
  local wg_server_status = {}
  local proxy_mode = {}
  local resp = utils.call_rpc("vpn-policy", "get_global_policy")
  if not resp or (type(resp) ~= "table") then
    return
  end
  local policy = resp
  resp = utils.call_rpc("ovpn-client", "get_status")
  if resp then
    if type(resp) == "table" then
      ovpn_client_status = resp
    end
  end
  if ovpn_client_status.group_id and ovpn_client_status.client_id then
    local t11 = {}
    t11.group_id = ovpn_client_status.group_id
    t11.client_id = ovpn_client_status.client_id
    resp = utils.call_rpc("ovpn-client", "get_setting", t11)
    if resp and type(resp) == "table" then
      ovpn_client_status.setting = resp
    end
  end
  resp = utils.call_rpc("wg-client", "get_status")
  if resp then
    if type(resp) == "table" then
      wg_client_status = resp
    end
  end
  if wg_client_status.group_id and wg_client_status.peer_id then
    t11 = {}
    t11.group_id = wg_client_status.group_id
    t11.peer_id = wg_client_status.peer_id
    resp = utils.call_rpc("wg-client", "get_setting", t11)
    if resp and type(resp) == "table" then
      wg_client_status.setting = resp
    end
  end
  resp = utils.call_rpc("ovpn-server", "get_status")
  if resp then
    if type(resp) == "table" then
      ovpn_server_status = resp
    end
  end
  resp = utils.call_rpc("ovpn-server", "get_setting")
  if resp and type(resp) == "table" then
    ovpn_server_status.setting = resp
  end
  resp = utils.call_rpc("wg-server", "get_status")
  if resp then
    if type(resp) == "table" then
      wg_server_status = resp.server
    end
  end
  resp = utils.call_rpc("wg-server", "get_setting")
  if resp and type(resp) == "table" then
    wg_server_status.setting = resp
  end
  resp = utils.call_rpc("vpn-policy", "get_proxy_mode")
  if resp then
    if type(resp) == "table" then
      if resp then proxy_mode = resp end
    end
  end
  resp = utils.call_rpc("vpn-policy", "get_domain_policy")
  proxy_mode.domain_policy = resp
  resp = utils.call_rpc("vpn-policy", "get_mac_policy")
  proxy_mode.mac_policy = resp
  resp = utils.call_rpc("vpn-policy", "get_vlan_policy")
  proxy_mode.vlan_policy = resp
  local vpn_client = {global_policy = {wan_access = policy.wan_access, kill_switch = policy.kill_switch, service_policy = policy.service_policy},
                      proxy_mode = proxy_mode,
                      ovpn_client = ovpn_client_status,
                      wg_client = wg_client_status}
  local vpn_server = {global_policy = {vpn_server_policy = policy.vpn_server_policy},
                      ovpn_server = ovpn_server_status,
                      wg_server = wg_server_status}
  return {vpn_client = vpn_client, vpn_server = vpn_server}
end,
                           set_callback = function(attr_name, value)
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    return nil
  end
  if not value then
    local ovpn_server = {}
    return ovpn_server
  end
  if attr_name == "vpn_server" then
    if type(value) == "table" and type(value.ovpn_server) == "table" and ovpn_server and type(ovpn_server.setting) == "table" then
      do
        utils.call_rpc("ovpn-server", "set_setting", ovpn_server.setting)
      end
      if type(value) == "table" and type(value.wg_server) == "table" and wg_server and type(wg_server.setting) == "table" then
      end
      do
        utils.call_rpc("wg-server", "set_setting", wg_server.setting)
      end
      if type(value) == "table" and type(value.global_policy) == "table" then
      end
      do
        local global_policy = value.global_policy
        utils.call_rpc("vpn-policy", "set_global_policy", global_policy)
      end
    end
  end
  if attr_name == "vpn_client" then
    if type(value) == "table" and type(value.ovpn_client) == "table" and ovpn_client and type(ovpn_client.setting) == "table" then
      do
        ovpn_client.setting.group_id = ovpn_client.group_id
        ovpn_client.setting.client_id = ovpn_client.client_id
        utils.call_rpc("ovpn-client", "set_setting", ovpn_client.setting)
      end
      if type(value) == "table" and type(value.wg_client) == "table" and wg_client and type(wg_client.setting) == "table" then
      end
      do
        wg_client.setting.group_id = wg_client.group_id
        wg_client.setting.peer_id = wg_client.peer_id
        utils.call_rpc("wg-client", "set_setting", wg_client.setting)
      end
      if type(value) == "table" and type(value.global_policy) == "table" then
      end
      do
        local global_policy = value.global_policy
        utils.call_rpc("vpn-policy", "set_global_policy", global_policy)
      end
      if type(value) == "table" and type(value.proxy_mode) == "table" then
      end
      do
        local proxy_mode = value.proxy_mode
        t7 = {mode = proxy_mode.mode}
        utils.call_rpc("vpn-policy", "set_proxy_mode", t7)
        if proxy_mode.mode == 3 then
          utils.call_rpc("vpn-policy", "set_domain_policy", proxy_mode.domain_policy)
        elseif proxy_mode.mode == 4 then
          utils.call_rpc("vpn-policy", "set_mac_policy", proxy_mode.mac_policy)
        elseif proxy_mode.mode == 5 then
          utils.call_rpc("vpn-policy", "set_vlan_policy", proxy_mode.vlan_policy)
        end
      end
    end
  end
end}
return M

