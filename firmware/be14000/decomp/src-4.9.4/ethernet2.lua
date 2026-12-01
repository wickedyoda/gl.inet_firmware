-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "ethernet2.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local sys = require("eco.sys")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local IPV4_ONLY = 0
local IPV6_ONLY = 1
local IPV4_AND_IPV6 = 2
local ONLINE = 0
local OFFLINE = 1
local iface_status = {Disconnected = 0,
                      Connected = 1,
                      Connecting = 2,
                      Not_Connect_Phycially = 3}
local wan_status = {enabled = 0,
                    disabled = 1}
function M.compareAndUpdate(target, source)
  for key, value in pairs(source) do
    if type(value) == "table" then
      if not target[key] then
        target[key] = {}
      end
      M.compareAndUpdate(target[key], value)
    else
      target[key] = value
    end
  end
end
local get_cable_config = function(config)
  if not config or (type(config) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local resp = {}
  resp.mode = config.mode or 0
  resp.protocol = config.protocol or ""
  resp.ipv6 = {ip = {},
               dns = {},
               gateway = {}}
  if config.ipv4 then
    do
      local ip, mask = string.match(config.ipv4.ip, "([^/]+)/(%d+)")
      mask = sys.sh("ipcalc.sh " .. ip .. " " .. mask):match("NETMASK=([%d%.]+)")
      resp.ipv4 = {ip = ip,
                       netmask = mask,
                       gateway = config.ipv4.gateway,
                       dns = config.ipv4.dns}
    end
  end
  if config.ipv6 then
    do
      local only_dns = {}
      local only_gateway = {}
      local only_ip = {}
      local to_only_dns = {}
      for _, res in pairs(config.ipv6) do
        utils.unique(only_dns, res.dns)
        utils.unique(only_gateway, res.gateway)
        utils.unique(only_ip, res.ip)
      end
      for _, dns in ipairs(only_dns) do
        local key = utils.sort_dns(dns)
        if not to_only_dns[key] then
          for _, k in ipairs(dns) do
            resp.ipv6.dns[#resp.ipv6.dns + 1] = k
          end
          to_only_dns[key] = true
        end
      end
      for _, gateway in ipairs(only_gateway) do
        resp.ipv6.gateway[#resp.ipv6.gateway + 1] = gateway
      end
      for _, ip in ipairs(only_ip) do
        resp.ipv6.ip[#resp.ipv6.ip + 1] = ip
      end
    end
  end
  return resp
end
M.attributes.ethernet2 = {get_callback = function()
  local secondwan, status_v4, status_v6
  local cable_status = utils.call_rpc("cable", "get_status")
  if not cable_status or not cable_status.secondwan then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  secondwan = get_cable_config(cable_status.secondwan)
  secondwan.enabled = secondwan.mode == wan_status.enabled
  local cable_config = utils.call_rpc("cable", "get_config", {secondwan = true})
  if not cable_config then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if cable_status.secondwan.status == iface_status.Not_Connect_Phycially then
    if secondwan.ipv4 == nil then
      secondwan.ipv4 = cable_config.ipv4
    end
    if secondwan.protocol == "" then
      secondwan.protocol = cable_config.protocol
    end
  end
  if type(cable_config.mtu) == "number" and cable_config.mtu ~= 0 then
    secondwan.mtu = cable_config.mtu
  end
  if type(cable_config.ttl) == "number" and cable_config.ttl ~= 0 then
    secondwan.ttl = cable_config.ttl
  end
  if type(cable_config.ttl_ipv6) == "number" and cable_config.ttl_ipv6 ~= 0 then
    secondwan.hl = cable_config.ttl_ipv6
  end
  if type(cable_config.vlanid) == "number" and cable_config.vlanid ~= 0 then
    secondwan.vlan_id = cable_config.vlanid
  end
  if type(cable_status.secondwan.status) == "number" then
    secondwan.status = cable_status.secondwan.status
  else
    secondwan.status = 0
  end
  local secondwan_mode = cable_config.username or ""
  secondwan.username = secondwan_mode
  secondwan_mode = cable_config.password or ""
  secondwan.password = secondwan_mode
  secondwan_mode = utils.call_rpc("kmwan", "get_config")
  local secondwan_status = utils.call_rpc("kmwan", "get_status")
  local secondwan_up = ubus.call("network.interface.secondwan", "status") or {}
  secondwan_up = secondwan_up.up or false
  local secondwan6_up = ubus.call("network.interface.secondwan6", "status") or {}
  secondwan6_up = secondwan6_up.up or false
  if not secondwan_mode or not secondwan_status then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if secondwan_status.interfaces then
    for _, online in ipairs(secondwan_status.interfaces) do
      if online.interface == "secondwan" then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if secondwan_mode.interfaces then
    for _, mode in ipairs(secondwan_mode.interfaces) do
      if mode.interface == "secondwan" then
        if mode.enable_check == true then
          if mode.track_proto == IPV4_ONLY then
            secondwan.online = status_v4 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV6_ONLY then
            secondwan.online = status_v6 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV4_AND_IPV6 then
            secondwan.online = (status_v4 == ONLINE and status_v6 == ONLINE) and ONLINE or OFFLINE
          end
        elseif secondwan_up ~= true then
        else
          secondwan.online = ONLINE
        end
      end
    end
    if secondwan_up == false and secondwan6_up == false then
      secondwan.online = OFFLINE
    end
  end
  if secondwan.mode == 1 then
    local status = {enabled = false,
                      online = OFFLINE,
                      status = secondwan.status,
                      protocol = "dhcp"}
    return status
  end
end,
                          set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "Invalid parameter"}
  end
  local wan_status_change = false
  local value = values
  value.secondwan = true
  local secondwan = M.attributes.ethernet2.get_callback()
  if secondwan == nil then
    return {code = CLOUD_ERR_RPC_CALL_FAIL, msg = "secondwan not found"}
  end
  secondwan.ipv6 = nil
  secondwan.online = nil
  secondwan.mode = nil
  secondwan.status = nil
  if type(value.ipv4) == "table" and type(value.ipv4.dns) == "table" and type(secondwan.ipv4) == "table" then
    secondwan.ipv4.dns = nil
  end
  M.compareAndUpdate(secondwan, value)
  if not secondwan.enabled then
    if (not wan_status_change) then
      return 0
    end
    local param = {}
    param.mode = "lan"
    param.name = "secondwan"
    local resp = utils.set_rpc("cable", "set_port_config", param)
    if resp and resp.err_code ~= 0 then
      do
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
    return 0
  end
  if type(secondwan.hl) ~= "number" or secondwan.hl == 0 then
    secondwan.hl = nil
  else
    secondwan.ttl_ipv6 = secondwan.hl
  end
  if type(secondwan.vlan_id) ~= "number" or secondwan.vlan_id == 0 then
    secondwan.vlan_id = nil
  else
    secondwan.vlanid = secondwan.vlan_id
  end
  if type(secondwan.mtu) ~= "number" or secondwan.mtu == 0 then
    secondwan.mtu = nil
  end
  if type(secondwan.ttl) ~= "number" or secondwan.ttl == 0 then
    secondwan.ttl = nil
  end
  if wan_status_change then
    do
      local curr_config = utils.call_rpc("cable", "get_ports_config")
      local macaddr = {}
      if type(curr_config) == "table" then
        for _, port in ipairs(curr_config.ports) do
          if port.name == "secondwan" then
            macaddr.mode = "default"
            macaddr.macaddr = port.defmacaddr
            break
          end
        end
      end
      if macaddr.mode ~= "default" then
        return t6
      end
      local param = {}
      param.mode = "wan"
      param.name = "secondwan"
      local resp = utils.set_rpc("cable", "set_port_config", param)
      if resp and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
    local resp = utils.set_rpc("cable", "set_config", secondwan)
    if resp and resp.err_code ~= 0 then
    end
    do
      return {code = resp.err_code, msg = resp.err_msg}
    end
  end
  ubus.send("gl-cloud", {feature = "ethernet2"})
  return {code = 0}
end}
M.commands.ethernet2 = {}
M.events.ethernet2 = {}
return M

