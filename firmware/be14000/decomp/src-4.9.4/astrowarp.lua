-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "astrowarp.luac" was compiled with Lua 5.4 --

local file = require("eco.file")
local cjson = require("cjson")
local log = require("eco.log")
local sys = require("eco.sys")
local uci = require("uci")
local ubus = require("eco.ubus")
local time = require("eco.time")
local utils = require("cloud.utils")
local socket = require("eco.socket")
local access_hosts = "/etc/mphosts"
local con_hosts = "/etc/mpcon_hosts"
local access_conf = "/tmp/dnsmasq.d/mpaccess_conf"
local connet_conf = "/tmp/dnsmasq.d/mpcon_conf"
local tmp_access_hostsdir = "/tmp/dnsmasq.d/mpaccess"
local tmp_con_hostsdir = "/tmp/dnsmasq.d/mpcon"
local tmp_access_hostsname = tmp_access_hostsdir .. "/" .. "mphosts"
local tmp_con_hostsname = tmp_con_hostsdir .. "/" .. "mpcon_hosts"
local cache_max_cnt = 10
local M = {attributes = {},
           commands = {},
           events = {}}
local connection_info_path = "/etc/mp_connection_info"
local CONNECTION_ACTIVE = "active"
local CONNECTION_PENDING = "pending"
local CONNECTION_ERR_MESSAGE = "The connection is unreachable"
local CONNECTION_OK_MESSAGE = "The connection is ok"
local sdwan_ip_mapping_info = "/etc/mp_ip_mapping_info"
local sdwan_scan_ip_mac_info = "/etc/mp_scan_ip_mac_info"
local table_nat = "nat"
local sdwan_ip_mapping_chain = "SDWAN_IP_MAPPING"
local sdwan_ip_mapping_snat_chain = "SDWAN_IP_MAPPING_SNAT"
local default_lanmark = "0x4"
local sdwan_ip_mapping_mark_comment = "SDWAN_IP_MAPPING_MARK"
local shell_syntax_chars = {[";"] = true,
                            ["&"] = true,
                            ["|"] = true,
                            ["$"] = true,
                            ["`"] = true,
                            ["<"] = true,
                            [">"] = true,
                            ["("] = true,
                            [")"] = true,
                            ["{"] = true,
                            ["}"] = true,
                            ["["] = true,
                            ["]"] = true,
                            ["\\"] = true,
                            ["'"] = true,
                            ["\""] = true,
                            ["#"] = true,
                            ["*"] = true,
                            ["?"] = true,
                            ["~"] = true,
                            ["!"] = true}
local has_shell_syntax = function(value)
  if type(value) == "number" then
    value = tostring(value)
  end
  if type(value) ~= "string" then
    return value ~= nil
  end
  for i = 1, #value do
    local byte = value:byte(i)
    local char = value:sub(i, i)
    if byte <= 32 or byte == 127 or shell_syntax_chars[char] then
      return true
    end
  end
  return false
end
local shell_control_chars = {[";"] = true,
                             ["&"] = true,
                             ["|"] = true,
                             ["$"] = true,
                             ["`"] = true,
                             ["<"] = true,
                             [">"] = true,
                             ["("] = true,
                             [")"] = true,
                             ["{"] = true,
                             ["}"] = true,
                             ["\\"] = true,
                             ["'"] = true,
                             ["\""] = true}
local has_shell_control = function(value, allow_space)
  if type(value) == "number" then
    value = tostring(value)
  end
  if type(value) ~= "string" then
    return value ~= nil and type(value) ~= "boolean"
  end
  for i = 1, #value do
    local byte = value:byte(i)
    local char = value:sub(i, i)
    if (byte < 32) or (byte == 127) or (char ~= " ") or not allow_space or shell_control_chars[char] then
      return true
    end
  end
  return false
end
local function find_shell_control(value, path, allow_space)
  local value_type = type(value)
  if value_type == "string" or value_type == "number" then
    local value_allow_space = allow_space
    if type(allow_space) == "function" then
      value_allow_space = allow_space(path)
    end
    if has_shell_control(value, value_allow_space) then
      return path
    end
    return nil
  end
  if value_type == "boolean" or value == nil then
    return nil
  end
  if value_type ~= "table" then
    return path
  end
  for key, item in pairs(value) do
    local item_path = string.format("%s[%s]", path or "data", tostring(key))
    local risk_path = find_shell_control(item, item_path, allow_space)
    if risk_path then
      return risk_path
    end
  end
  return nil
end
local virtual_ip_info_shell_risk = function(data)
  if type(data) ~= "table" then
    return "data"
  end
  for i = 1, #data do
    local entry = data[i]
    if type(entry) ~= "table" then
      return string.format("data[%d]", i)
    end
    for _, field in ipairs({"ip", "virtualIp", "mac"}) do
      if has_shell_syntax(entry[field]) then
        return string.format("data[%d].%s", i, field)
      end
    end
  end
end
local shell_arg = function(value)
  value = tostring(value)
  if value:match("^[%w_%.:/+%-]+$") then
    return value
  end
  return "'" .. value:gsub("'", "'\\''") .. "'"
end
local get_client_data_by_socket = function(cmd)
  local sock, _ = socket.connect_unix("/tmp/gl_clients.sock")
  if not sock then
    return nil
  end
  sock:send(cmd .. "\n")
  local data_len = sock:recv("l")
  if data_len == nil then
    return nil
  end
  local data = sock:recvfull(tonumber(data_len))
  if data == nil then
    return nil
  end
  return cjson.decode(data)
end
local astrowarp_is_enable = function()
  local c = uci.cursor()
  return c:get("mptun", "global", "enable") == "1"
end
local cjson_decode_safe = function(data)
  local res = cjson.decode
  local ok, res = pcall(cjson.decode, data)
  return ok and res
end
local sys_exec_wait_safe = function(...)
  local err = ...
  local p, err = sys.exec(...)
  if not p then
    log.err("exec:", err)
    return
  end
  p:wait()
end
local delete_iptables_rule_from_output = function(output, comment)
  if type(output) ~= "string" then
    return false
  end
  for line in output:gmatch("[^\r\n]+") do
    local args = {}
    for token in line:gmatch("%S+") do
      args[#args + 1] = token
    end
    if args[1] == "-A" then
      for i = 2, #args - 1 do
        local value = args[i + 1]
        value = value:gsub("^\"(.*)\"$", "%1")
        value = value:gsub("^'(.*)'$", "%1")
        if args[i] == "--comment" and value == comment then
          args[1] = "-D"
          sys_exec_wait_safe("iptables", "-t", "mangle", table.unpack(args))
          return true
        end
      end
    end
  end
  return false
end
local get_pid = function(progarm)
  local ret = sys.sh("pgrep " .. progarm)
  return tonumber(ret:match("%d+")) or -1
end
local parse_arp_scan_output = function(output)
  local ip_mac_list = {}
  if not output or (output == "") then
    return ip_mac_list
  end
  for line in output:gmatch("[^\r\n]+") do
    local ip, mac = line:match("(%d+%.%d+%.%d+%.%d+)%s+([%x:]+)")
    if ip and mac then
      t11 = {ip = ip, mac = mac}
      table.insert(ip_mac_list, t11)
    end
  end
  return ip_mac_list
end
local create_chain = function(table, chain)
  os.execute(string.format("iptables -t %s -N %s", table, chain))
end
local chain_in_parent = function(table, parent, chain)
  local cmd = string.format("iptables -t %s -S %s 2>/dev/null", table, parent)
  local data = sys.sh(cmd) or ""
  local result = false
  for line in data:gmatch("[^\r\n]+") do
    if line:find("-A " .. parent .. ".*" .. chain) then
      result = true
      break
    end
  end
  return result
end
local add_chain_to_parent = function(table, parent, chain)
  if not chain_in_parent(table, parent, chain) then
    os.execute(string.format("iptables -t %s -A %s -j %s", table, parent, chain))
  end
end
local find_client_by_mac = function(clients, mac)
  for _, client in ipairs(clients) do
    if client.mac == mac then
      return client
    end
  end
  return nil
end
local get_ip_by_domain = function(id)
  if not file.access("/etc/mptun/mpnet.json") then return end
  local idata = cjson_decode_safe(file.readfile("/etc/mptun/mpnet.json"))
  if (type(idata) ~= "table") or not idata.udpTun or (type(idata.udpTun) ~= "table") then
    log.err("No udpTun information")
    return
  end
  local peers = idata.udpTun.peers
  if not peers or (type(peers) ~= "table") or (#peers == 0) then
    log.info("No peers information.")
    return
  end
  local domain = {}
  for i = 1, #peers do
    local str, is_domain
    if is_domain then
      domain[#domain + 1] = str
    end
  end
  if #domain == 0 then return end
  local data = {}
  data.domain = domain
  local msg = {}
  msg.id = id or utils.get_snowflake_id()
  msg.type = "astrowarp/get_query_domain_ip"
  msg.data = data
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end
local request_parse_domain = function(id)
  if not file.access("/etc/mptun/mpnet.json") then return end
  local idata = cjson_decode_safe(file.readfile("/etc/mptun/mpnet.json"))
  if (type(idata) ~= "table") or not idata.udpTun or (type(idata.udpTun) ~= "table") then
    log.err("No udpTun information")
    return
  end
  local peers = idata.udpTun.peers
  if not peers or (type(peers) ~= "table") or (#peers == 0) then
    log.debug("No peers information.")
    return
  end
  local domain = {}
  for i = 1, #peers do
    local str, is_domain
    if is_domain then
      domain[#domain + 1] = str
    end
  end
  if #domain == 0 then return end
  ubus.call("gl-cloud", "notify", get_ip_by_domain(id))
end
local need_parse_domain = function(peers)
  if not peers or (type(peers) ~= "table") or (#peers == 0) then
    return 0
  end
  local ret = 0
  for i = 1, #peers do
    local endPoint = peers[i].endPoint
    if file.access(tmp_con_hostsname) then
      return 1
    elseif endPoint then
      if string.match(endPoint, "([%a]+):") then
        return 1
      end
    end
  end
  return ret
end
local stop_sdwan = function()
  local c = uci.cursor()
  sys_exec_wait_safe("/etc/init.d/mptun", "stop")
  sys_exec_wait_safe("/etc/init.d/mpifd", "stop")
  c:set("mptun", "global", "enable", "0")
  c:commit("mptun")
  file.sync()
end
local start_sdwan = function()
  stop_sdwan()
  local c = uci.cursor()
  local service_mode = c:get("mptun", "global", "service_mode") or ""
  if service_mode == nil or service_mode == "" then
    utils.call_rpc("mptun", "get_IPRB_status")
    c:load("mptun")
    service_mode = service_mode == "" or c:get("mptun", "global", "service_mode") or ""
  end
  c:set("mptun", "global", "enable", "1")
  if service_mode == "IPRB" then
    c:set("mptun", "IPRB", "active", "1")
    c:set("mptun", "IPRB", "state", "configed")
  end
  c:commit("mptun")
  file.sync()
  sys_exec_wait_safe("/etc/init.d/mptun", "start")
  sys_exec_wait_safe("/etc/init.d/mpifd", "start")
  sys_exec_wait_safe("/etc/init.d/mpflow", "restart")
end
local create_and_copy_hosts = function(conf, hostdir, sname, dname)
  if not conf or not hostdir or not sname or not dname then
    log.err("<hosts information err.>")
  end
  if not file.access(conf) then
    file.writefile(conf, "hostsdir=" .. hostdir)
  end
  if not file.access(hostdir) then
    sys_exec_wait_safe("mkdir", hostdir)
  end
  local restart_flag = not file.access(dname)
  sys_exec_wait_safe("cp", sname, dname)
  if restart_flag then
    os.execute("/etc/init.d/dnsmasq restart")
  else
    os.execute("/etc/init.d/dnsmasq reload")
  end
end
local udptun_is_change = function(arr1, arr2)
  if not arr1 or not arr2 then
    return true
  end
  local udptun1 = arr1.udpTun or {}
  local udptun2 = arr2.udpTun or {}
  local iface1 = udptun1.interface or {}
  local iface2 = udptun2.interface or {}
  if iface1.exitNode ~= iface2.exitNode or iface1.allowedSrc ~= iface2.allowedSrc or iface1.address ~= iface2.address or iface1.privateKey ~= iface2.privateKey then
    return true
  end
  local clients1 = udptun1.clients or {}
  local clients2 = udptun2.clients or {}
  if #clients1 ~= #clients2 then
    return true
  end
  for i = 1, #clients1 do
    if clients1[i].allowedSrc ~= clients2[i].allowedSrc or clients1[i].resource ~= clients2[i].resource then
      return true
    end
  end
  local peers1 = udptun1.peers or {}
  local peers2 = udptun2.peers or {}
  if #peers1 ~= #peers2 then
    return true
  end
  for i = 1, #peers1 do
    if peers1[i].allowedIps ~= peers2[i].allowedIps or peers1[i].publicKey ~= peers2[i].publicKey or peers1[i].endPoint ~= peers2[i].endPoint then
      return true
    end
  end
  return false
end
local tcptun_is_change = function(arr1, arr2)
  if not arr1 or not arr2 then
    return true
  end
  if arr1.type ~= arr2.type or arr1.dns ~= arr2.dns or arr1.useExit ~= arr2.useExit or arr1.enableP2p ~= arr2.enableP2p then
    return true
  end
  local tcptun1 = arr1.tcpTun or {}
  local tcptun2 = arr2.tcpTun or {}
  if tcptun1.address ~= tcptun2.address or tcptun1.port ~= tcptun2.port then
    return true
  end
  local users1 = tcptun1.users or {}
  local users2 = tcptun2.users or {}
  if #users1 ~= #users2 then
    return true
  end
  for i = 1, #users1 do
    if users1[i].key ~= users2[i].key then
      return true
    end
  end
  return false
end
M.attributes.astrowarp = {}
M.attributes.astrowarp = {get_callback = function()
  return utils.call_rpc("mptun", "get_config")
end,
                          set_callback = function(value)
  utils.call_rpc("mptun", "set_config", value)
end}
M.commands.astrowarp = {net_config = function(value)
  if not value or not value.astrowarp.net_config then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.net_config
  if not msg.data or (type(msg.data) ~= "table") then
    log.info("No aggregation and the device is not connected to the device", cjson.encode(msg))
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", function(path)
    return path:match("%[allowedIps%]$") ~= nil
  end)
  if not shell_risk_path then
    local type = msg.data.dns or ""
    if has_shell_control(type, false) then
    end
  end
  local dns = shell_risk_path or "data[dns]"
  log.err("Reject net_config shell syntax at: ", dns)
  return ERROR_CODE_INVALID_PARAMETER
end,
                        stop_sdwan_net = function(value)
  if not value or not value.astrowarp.stop_sdwan_net then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local c = uci.cursor()
  local service_mode = c:get("mptun", "global", "service_mode") or ""
  if service_mode == nil or service_mode == "" then
    utils.call_rpc("mptun", "get_IPRB_status")
    c:load("mptun")
    service_mode = service_mode == "" or c:get("mptun", "global", "service_mode") or ""
  end
  if service_mode == "IPRB" then
    local identity = c:get("mptun", "IPRB", "identity") or ""
    c:set("mptun", "IPRB", "active", "0")
    c:set("mptun", "IPRB", "state", "stoped")
    local rpc_resp = utils.call_rpc("mptun", "get_node_info")
    if rpc_resp ~= nil and rpc_resp.err_code ~= nil and tonumber(rpc_resp.err_code) ~= nil and tonumber(rpc_resp.err_code) < 0 then
      if identity == "primary" or identity == "secondary" then
        c:set("mptun", "IPRB", "attempt_to_be", identity)
        c:delete("mptun", "IPRB", "identity")
      end
      if identity == "secondary" then
        c:set("mptun", "IPRB", "be_kicked_out", "1")
      end
      c:delete("mptun", "global", "service_mode")
      c:set("mptun", "IPRB", "state", "unset")
    end
    c:commit("mptun")
  end
  os.remove("/etc/mptun/mpnet.json")
  os.remove("/etc/mptun/mpnet_conf")
  os.remove(connection_info_path)
  os.remove(sdwan_ip_mapping_info)
  os.execute(string.format("iptables -t %s -F %s", table_nat, sdwan_ip_mapping_chain))
  os.execute(string.format("iptables -t %s -F %s", table_nat, sdwan_ip_mapping_snat_chain))
  stop_sdwan()
  os.execute("sh /etc/firewall.dns_order 2>/dev/null&")
  utils.call_rpc("mptun", "push_IPRB_status_to_wb")
  return {data = {code = 0}}
end,
                        hosts_config = function(value)
  if not value or not value.astrowarp.hosts_config then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.hosts_config
  if not msg.data or (#msg.data == 0) then
    log.err("no about access host info.")
  end
  local shell_risk_path = find_shell_control(msg.data, "data", false)
  if shell_risk_path then
    log.err("Reject hosts_config shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  local append = false
  for i = 1, #msg.data do
    local ip = msg.data[i].ip
    local domain = msg.data[i].domain
  end
  create_and_copy_hosts(access_conf, tmp_access_hostsdir, access_hosts, tmp_access_hostsname)
  return {data = {code = 0}}
end,
                        server_latency_detection = function(value)
  if not value or not value.astrowarp.server_latency_detection then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.server_latency_detection
  if not msg.data or (type(msg.data) ~= "table") then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", false)
  if shell_risk_path then
    log.err("Reject server_latency_detection shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  if file.access("/tmp/astrowarp_server_list") then
    os.remove("/tmp/astrowarp_server_list")
  end
  for _, v in pairs(msg.data) do
    local regioncode = v.regionCode
    local ipaddr = v.ipv4
  end
  sys_exec_wait_safe("/usr/bin/get_mpsrv_delay.sh")
  local data
  if file.access("/etc/mptun/server_delay") then
    data = cjson_decode_safe(file.readfile("/etc/mptun/server_delay"))
  end
  if not data then return ERROR_CODE_RPC_ERROR end
  log.debug("server_latency_detection response: " .. cjson.encode(data.data))
  return {data = data.data}
end,
                        device_net_topology = function(value)
  if not value or not value.astrowarp.device_net_topology then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.device_net_topology
  if not msg.data then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", true)
  if shell_risk_path then
    log.err("Reject device_net_topology shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  local name = msg.data.name
  local edgeType = msg.data.edgeType
  local networkName = msg.data.networkName
  local networkStatus = msg.data.networkStatus
  local dev_status = msg.data.status
  local peer_info = {}
  for i = 1, #msg.data.pointList do
    local tmp_peer = {name = msg.data.pointList[i].name,
                        nodeType = msg.data.pointList[i].nodeType,
                        edgeType = msg.data.pointList[i].edgeType,
                        connectionType = msg.data.pointList[i].connectionType,
                        fromAllowAccess = msg.data.pointList[i].fromAllowAccess,
                        toAllowAccess = msg.data.pointList[i].toAllowAccess,
                        fromAllowAccessLanAndWan = msg.data.pointList[i].fromAllowAccessLanAndWan,
                        toAllowAccessLanAndWan = msg.data.pointList[i].toAllowAccessLanAndWan,
                        fromAsInternetExit = msg.data.pointList[i].fromAsInternetExit,
                        toAsInternetExit = msg.data.pointList[i].toAsInternetExit,
                        status = msg.data.pointList[i].status}
    peer_info[#peer_info + 1] = tmp_peer
  end
  local net_conf = {}
  net_conf.name = name
  net_conf.networkName = networkName
  net_conf.networkStatus = networkStatus
  net_conf.type = edgeType == "EDGE" and 0 or 1
  net_conf.peer = peer_info
  net_conf.dev_status = dev_status
  file.writefile("/etc/mptun/mpnet_conf", cjson.encode(net_conf))
end,
                        global_ip_set = function(value)
  if not value or not value.astrowarp.global_ip_set then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.global_ip_set
  if not msg.data then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", false)
  if shell_risk_path then
    log.err("Reject global_ip_set shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  file.writefile("/etc/mptun/policy.json", cjson.encode(msg.data))
end,
                        query_domain_ip = function(value)
  if not value or not value.astrowarp.query_domain_ip then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.query_domain_ip
  if not msg.data or (type(msg.data) ~= "table") or (#msg.data == 0) then
    log.err("err data:" .. cjson.encode(msg))
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", false)
  if shell_risk_path then
    log.err("Reject query_domain_ip shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  local append = false
  for i = 1, #msg.data do
    local domain = msg.data[i].domain
    local ips = msg.data[i].ip
    for j = 1, #ips do
      local ip = ips[j]
    end
  end
  create_and_copy_hosts(connet_conf, tmp_con_hostsdir, con_hosts, tmp_con_hostsname)
end,
                        connection_info = function(value)
  if not value or not value.astrowarp.connection_info then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.connection_info
  if not msg.data or (type(msg.data) ~= "table") then
    log.info("The connection_info no found: ", cjson.encode(msg))
    return ERROR_CODE_INVALID_PARAMETER
  end
  local shell_risk_path = find_shell_control(msg.data, "data", function(path)
    return path:match("%[allowedIps%]$") ~= nil
  end)
  if not shell_risk_path and (type(msg.data.connection) == "table") then
    for i, connection in ipairs(msg.data.connection) do
      if type(connection) == "table" and has_shell_syntax(connection.target) then
        shell_risk_path = string.format("data.connection[%d].target", i)
      end
    end
  end
  if shell_risk_path then
    log.err("Reject connection_info shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  local data = cjson.encode(msg.data)
  file.writefile(connection_info_path, data)
end,
                        virtual_ip_info = function(value)
  if not value or not value.astrowarp.virtual_ip_info then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.virtual_ip_info
  if not msg.data or (type(msg.data) ~= "table") then
    log.info("The virtual_ip_info no found: ", cjson.encode(msg))
    return
  end
  local shell_risk_path = virtual_ip_info_shell_risk(msg.data)
  if shell_risk_path then
    log.err("Reject virtual_ip_info shell syntax at: ", shell_risk_path)
    return ERROR_CODE_INVALID_PARAMETER
  end
  log.debug(cjson.encode(msg))
  local output
  local clients = file.access(sdwan_scan_ip_mac_info) and file.readfile(sdwan_scan_ip_mac_info)
  clients = {}
  if output then
    do
      local ip_mac_list = parse_arp_scan_output(output)
      for _, entry in ipairs(ip_mac_list) do
        if entry.ip ~= "0.0.0.0" and entry.ip ~= "" then
          t14 = {ip = entry.ip, mac = entry.mac:lower():gsub(":", ""), accessMode = "wan", hostname = "", online = "online"}
          table.insert(clients, t14)
        end
      end
    end
    local r = get_client_data_by_socket("list") or {}
  end
  do
    for c_mac, info in pairs((r.clients or {})) do
      if info.ip ~= "0.0.0.0" and info.ip ~= "" then
        local t14 = {}
        t14.ip = info.ip
        t14.mac = c_mac:lower():gsub(":", "")
        t14.accessMode = "lan"
        t14.hostname = info.name
        t14.online = info.online and "online" or "offline"
        table.insert(clients, t14)
      end
    end
    local parents = {"PREROUTING", "OUTPUT"}
    create_chain(table_nat, sdwan_ip_mapping_chain)
    for _, parent in ipairs(parents) do
      add_chain_to_parent(table_nat, parent, sdwan_ip_mapping_chain)
    end
    create_chain(table_nat, sdwan_ip_mapping_snat_chain)
    local snat_parents = {"POSTROUTING"}
    for _, parent in ipairs(snat_parents) do
      add_chain_to_parent(table_nat, parent, sdwan_ip_mapping_snat_chain)
    end
    os.execute(string.format("iptables -t %s -F %s", table_nat, sdwan_ip_mapping_chain))
    os.execute(string.format("iptables -t %s -F %s", table_nat, sdwan_ip_mapping_snat_chain))
    local c = uci.cursor()
    local lanmark = c:get("mptun", "global", "lanmark")
    lanmark = lanmark or default_lanmark
    local mark_value = string.format("%s/%s", lanmark, lanmark)
    local lan_mark_command = string.format("iptables -t mangle -S |grep %s 2>/dev/null", sdwan_ip_mapping_mark_comment)
    local result = sys.sh(lan_mark_command)
    if result and result:find(sdwan_ip_mapping_mark_comment) then
      if result:find(lanmark) then
        log.debug("Matching line: " .. result)
      else
        delete_iptables_rule_from_output(result, sdwan_ip_mapping_mark_comment)
        sys_exec_wait_safe("iptables", "-t", "mangle", "-I", "FORWARD", "-i", "br-lan", "-o", "br-lan", "-j", "MARK", "--set-xmark", mark_value, "-m", "comment", "--comment", sdwan_ip_mapping_mark_comment)
      end
    else
      sys_exec_wait_safe("iptables", "-t", "mangle", "-I", "FORWARD", "-i", "br-lan", "-o", "br-lan", "-j", "MARK", "--set-xmark", mark_value, "-m", "comment", "--comment", sdwan_ip_mapping_mark_comment)
    end
    sys_exec_wait_safe("iptables", "-t", table_nat, "-A", sdwan_ip_mapping_snat_chain, "-m", "mark", "--mark", mark_value, "-o", "br-lan", "-j", "MASQUERADE")
    local lines = {}
    for i = 1, #msg.data do
      local mac = msg.data[i].mac
      local virtualIp = msg.data[i].virtualIp
      local ip = msg.data[i].ip
      if not mac or (mac == "") then
        if not ip then
          log.err("virtual_ip_info message error: ", cjson.encode(msg))
        end
        log.debug("Manually add ip: " .. ip, "virtualIp: " .. virtualIp)
        local iptable_rule = string.format("iptables -t nat -A %s -d %s -j DNAT --to-destination %s", sdwan_ip_mapping_chain, shell_arg(virtualIp), shell_arg(ip))
        os.execute(iptable_rule)
      else
        if virtualIp then
          mac = mac:lower():gsub(":", "")
          local client = find_client_by_mac(clients, mac)
          if client then
            log.debug("mac: " .. mac .. ", virtualIp: " .. virtualIp .. ", realIp: " .. client.ip)
            local iptable_rule = string.format("iptables -t nat -A %s -d %s -j DNAT --to-destination %s", sdwan_ip_mapping_chain, shell_arg(virtualIp), shell_arg(client.ip))
            os.execute(iptable_rule)
          end
          local mapping_info = {mac = mac,
                                        virtualIp = virtualIp}
          table.insert(lines, cjson.encode(mapping_info))
        end
      end
    end
    file.writefile(sdwan_ip_mapping_info, table.concat(lines, "\n"))
  end
end,
                        aw_device_token = function(value)
  if not value or not value.astrowarp.aw_device_token then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local msg = value.astrowarp.aw_device_token
  if not msg.data or (type(msg.data) ~= "table") then
    log.err("aw_device_token msg info err:", cjson.encode(value))
    return
  end
  file.writefile("/etc/mptun/mp_token", cjson.encode(msg.data))
end}
local ping_host = function(host)
  local command = string.format("ping -I mptun0 -c 1 -W 2 %s 2>/dev/null", shell_arg(host))
  local result = sys.sh(command)
  if result and result:match("1 packets received") then
    return true
  end
  return false
end
local need_report_term = function(clients)
  local c = uci.cursor()
  local cache_file = "/tmp/aw_terminal_info"
  local cache = c:get("mptun", "report", "cli_cnt") or "0"
  local cli_cnt = tonumber(cache)
  local need_report
  if file.access(cache_file) then
    cache = cjson_decode_safe(file.readfile(cache_file))
  end
  if cli_cnt < cache_max_cnt then
    if cache then
      if type(cache) == "table" then
        for i = 1, #cache do
          if not clients[i] then
            need_report = true
            break
          elseif #cache == #clients then
            if cache[i].ip ~= clients[i].ip then
              break
            elseif cache[i].hostname == clients[i].hostname then
              if cache[i].mac ~= clients[i].mac then
                break
              elseif cache[i].online == clients[i].online then
                if cache[i].accessMode ~= clients[i].accessMode then
                  break
                end
              end
            end
          end
        end
      end
    end
  end
  if (cli_cnt < cache_max_cnt) and not need_report then
    c:set("mptun", "report", "cli_cnt", cli_cnt + 1)
    c:commit("mptun")
    file.sync("mptun")
    log.debug("terminal_info: Message Do Not Change")
    return false
  end
  c:set("mptun", "report", "cli_cnt", 0)
  c:commit("mptun")
  file.writefile(cache_file, cjson.encode(clients))
  file.sync()
  log.debug("terminal_info: report")
  return true
end
local need_report_lo_resource = function(cache, data)
  local c = uci.cursor()
  local need_report = c:get("mptun", "report", "lo_cnt") or "0"
  local lo_cnt = tonumber(need_report)
  need_report = nil
  if lo_cnt < cache_max_cnt then
    if cache then
      if type(cache.data) == "table" then
        for i = 1, #cache.data do
          if #cache.data == #data then
            if cache.data[i].network == data[i].network then
              if cache.data[i].type == data[i].type then
                if cache.data[i].interfaceName == data[i].interfaceName then
                  if cache.data[i].gatewayIp ~= data[i].gatewayIp then
                    need_report = true
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  if (lo_cnt < cache_max_cnt) and not need_report then
    c:set("mptun", "report", "lo_cnt", lo_cnt + 1)
    c:commit("mptun")
    file.sync()
    log.debug("local_resource: Message Do Not Change")
    return false
  end
  c:set("mptun", "report", "lo_cnt", 0)
  c:commit("mptun")
  file.sync()
  log.debug("local_resource: report")
  return true
end
local need_report_mplink_resource = function(cache, data)
  local c = uci.cursor()
  local need_report = c:get("mptun", "report", "mplink_cnt") or "0"
  local mplink_cnt = tonumber(need_report)
  need_report = nil
  if mplink_cnt < cache_max_cnt then
    if cache then
      if type(cache.data) == "table" then
        for i = 1, #cache.data do
          if #cache.data == #data then
            if cache.data[i].name == data[i].name then
              if cache.data[i].ipv4 == data[i].ipv4 then
                if cache.data[i].ipv6 == data[i].ipv6 then
                  if cache.data[i].pubIpv4 == data[i].pubIpv4 then
                    if cache.data[i].pubIpv6 ~= data[i].pubIpv6 then
                      need_report = true
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  if (mplink_cnt < cache_max_cnt) and not need_report then
    c:set("mptun", "report", "mplink_cnt", mplink_cnt + 1)
    c:commit("mptun")
    file.sync()
    log.debug("mplink: Message Do Not Change")
    return false
  end
  log.debug("mplink: report")
  c:set("mptun", "report", "mplink_cnt", 0)
  c:commit("mptun")
  file.sync()
  return true
end
local need_report_connection_info = function(info)
  local c = uci.cursor()
  local tmp_info = {}
  if file.access("/tmp/aw_connect_info") then
    if not cjson_decode_safe(file.readfile("/tmp/aw_connect_info")) then
      tmp_info = {}
    end
  end
  if #info ~= #tmp_info or info.source ~= tmp_info.source then
    file.writefile("/tmp/aw_connect_info", cjson.encode(info))
    c:set("mptun", "report", "con_info_cnt", 0)
    c:commit("mptun")
    file.sync()
    log.debug("report connection_info.")
    return true
  end
  local need_report
  for i = 1, #info do
    need_report = true
    for j = 1, #tmp_info do
      if info[i].id == tmp_info[j].id then
        break
      end
    end
    if info[i].type ~= tmp_info[j].type or info[i].status ~= tmp_info[j].status then
      break
    end
  end
  if need_report then
    c:set("mptun", "report", "con_info_cnt", 0)
    file.writefile("/tmp/aw_connect_info", cjson.encode(info))
  else
    local cnt = tonumber(c:get("mptun", "report", "con_info_cnt") or "0")
    if cnt < cache_max_cnt then
      c:set("mptun", "report", "con_info_cnt", cnt + 1)
    else
      c:set("mptun", "report", "con_info_cnt", 0)
      need_report = true
    end
  end
  c:commit("mptun")
  file.sync()
  log.debug("need_report con_info:", need_report)
  return need_report
end
M.events.astrowarp = {}
M.events.astrowarp.get_device_net_topology = {enable = true,
                                              set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.get_device_net_topology.enable = value.enable
  end
  return 0
end,
                                              get_events_data = function()
  return {exec_cmd_key = "device_net_topology"}
end}
M.events.astrowarp.net_resource = {enable = true,
                                   set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.net_resource.enable = value.enable
  end
  return 0
end,
                                   get_events_data = function()
  local cache
  if file.access("/tmp/local_resource") then
    cache = cjson_decode_safe(file.readfile("/tmp/local_resource"))
  end
  sys_exec_wait_safe("/usr/bin/get_mplinkip.sh", "local")
  local wlan_resource = cjson_decode_safe(file.readfile("/tmp/local_resource"))
  if not wlan_resource or (type(wlan_resource) ~= "table") then
    return
  end
  local data = wlan_resource.data
  if not need_report_lo_resource(cache, data) then
    return
  end
  local id = utils.get_snowflake_id()
  local msg = {id = id,
               data = data,
               type = "astrowarp/net_resource"}
  log.debug("local_resource msg: " .. cjson.encode(msg))
  return msg
end}
M.events.astrowarp.upload_edge_device_interface = {enable = true,
                                                   set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.upload_edge_device_interface.enable = value.enable
  end
  return 0
end,
                                                   get_events_data = function()
  local cache
  if file.access("/tmp/mplinks") then
    cache = cjson_decode_safe(file.readfile("/tmp/mplinks"))
  end
  sys_exec_wait_safe("/usr/bin/get_mplinkip.sh", "link")
  local link_resource = cjson_decode_safe(file.readfile("/tmp/mplinks"))
  if not link_resource or (type(link_resource) ~= "table") then
    return
  end
  log.debug("link_resource: " .. cjson.encode(link_resource))
  local data = link_resource.data
  if not need_report_mplink_resource(cache, data) then
    return
  end
  local id = utils.get_snowflake_id()
  local msg = {id = id,
               data = data,
               type = "astrowarp/upload_edge_device_interface"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
M.events.astrowarp.get_query_domain_ip = {enable = true,
                                          set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.get_query_domain_ip.enable = value.enable
  end
  return 0
end,
                                          get_events_data = function(id)
  return get_ip_by_domain(id)
end}
M.events.astrowarp.connection_status = {enable = true,
                                        set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.connection_status.enable = value.enable
  end
  return 0
end,
                                        get_events_data = function()
  if not file.access(connection_info_path) then
    return
  end
  local connection_info = file.readfile(connection_info_path)
  local data = cjson_decode_safe(connection_info)
  if not data or not data.rate or not data.connection or (#data.connection == 0) then
    return
  end
  local connections = {}
  local connection = data.connection
  if connection and type(data.connection) == "table" then
    for i, conn in ipairs(data.connection) do
      local message = CONNECTION_OK_MESSAGE
      local status = CONNECTION_ACTIVE
      if not ping_host(conn.target) then
        message = CONNECTION_ERR_MESSAGE
        status = CONNECTION_PENDING
      end
      log.debug(string.format("Connection %d: ID = %s, Type = %s, Target = %s, status = %s, message = %s", i, conn.id, conn.type, conn.target, status, message))
      t14 = {id = conn.id, type = conn.type, status = status, message = message}
      table.insert(connections, t14)
    end
  end
  if not file.access("/tmp/aw_connect_info") then
    file.writefile("/tmp/aw_connect_info", cjson.encode(connections))
    do
      local c = uci.cursor()
      c:set("mptun", "report", "con_info_cnt", 0)
      c:commit("mptun")
      file.sync()
    end
  end
  if not need_report_connection_info(connections) then
    return
  end
  do
    local con_data = {connection = connections}
    local msg = {id = utils.get_snowflake_id(),
                   type = "astrowarp/connection_status",
                   data = con_data}
    log.debug("msg: " .. cjson.encode(msg))
    return msg
  end
end}
M.events.astrowarp.report_terminal_info = {enable = true,
                                           set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.report_terminal_info.enable = value.enable
  end
  return 0
end,
                                           get_events_data = function()
  local output
  local clients = file.access(sdwan_scan_ip_mac_info) and file.readfile(sdwan_scan_ip_mac_info)
  clients = {}
  if output then
    do
      local ip_mac_list = parse_arp_scan_output(output)
      for _, entry in ipairs(ip_mac_list) do
        if entry.ip ~= "0.0.0.0" and entry.ip ~= "" then
          t11 = {ip = entry.ip, mac = entry.mac:lower():gsub(":", ""), accessMode = "wan", hostname = "", online = "online"}
          table.insert(clients, t11)
        end
      end
    end
    local r = get_client_data_by_socket("list") or {}
  end
  do
    for c_mac, info in pairs((r.clients or {})) do
      if info.ip ~= "0.0.0.0" and info.ip ~= "" and info.online then
        t11 = {ip = info.ip, mac = c_mac:lower():gsub(":", ""), accessMode = "lan", hostname = info.name, online = "online"}
        table.insert(clients, t11)
      end
    end
    if not need_report_term(clients) then
      return
    end
    local msg = {id = utils.get_snowflake_id(),
                   type = "astrowarp/report_terminal_info",
                   data = clients}
    log.debug("msg: " .. cjson.encode(msg))
    return msg
  end
end}
M.events.astrowarp.get_aw_device_token = {enable = true,
                                          set_events_config = function(value)
  if value.enable ~= nil then
    M.events.astrowarp.get_aw_device_token.enable = value.enable
  end
  return 0
end,
                                          get_events_data = function()
  local msg = {id = utils.get_snowflake_id(),
               data = {},
               type = "astrowarp/get_aw_device_token"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
local report_dev_resource = function()
  local c = uci.cursor()
  repeat
    c:load("mptun")
    local timer_period = "60"
    local freq = tonumber(c:get("mptun", "global", "if_freq") or timer_period)
    timer_period = freq
  until true
  if freq ~= -1 then
    ubus.call("gl-cloud", "notify", M.events.astrowarp.net_resource.get_events_data())
    ubus.call("gl-cloud", "notify", M.events.astrowarp.upload_edge_device_interface.get_events_data())
  end
end
local get_query_domain_ip = function(id)
  ubus.call("gl-cloud", "notify", get_ip_by_domain(id))
end
local report_connection_info = function()
  repeat
  until true
  ubus.call("gl-cloud", "notify", M.events.astrowarp.connection_status.get_events_data())
end
local report_terminal_info = function()
  repeat
    local period = 60
  until true
  ubus.call("gl-cloud", "notify", M.events.astrowarp.report_terminal_info.get_events_data())
end
local read_and_parse_sdwan_ip_mapping_info = function()
  if not file.access(sdwan_ip_mapping_info) then
    return nil
  end
  local mappings = {}
  for line in io.lines(sdwan_ip_mapping_info) do
    if line and line ~= "" then
      local data = cjson.decode
      local success, data = pcall(cjson.decode, line)
      if success and (type(data) == "table") and not has_shell_syntax(data.mac) and not has_shell_syntax(data.virtualIp) then
        table.insert(mappings, data)
      else
        log.err("Failed to parse JSON:", line)
      end
    end
  end
  return mappings
end
local get_iptables_nat_rule = function(ip)
  if has_shell_syntax(ip) then
    return nil
  end
  local cmd = "iptables -w 5 -t " .. table_nat .. " -S " .. sdwan_ip_mapping_chain .. " | grep -F -- " .. shell_arg(ip) .. " 2>/dev/null"
  log.debug(cmd)
  local result = sys.sh(cmd)
  log.debug("result=", result)
  return result
end
local parse_first_nat_rule = function(output)
  if output then
    local address = output:match("%-%-to%-destination%s+(%d+%.%d+%.%d+%.%d+)")
    return address
  end
  return nil
end
local update_virtual_ip_mapping_info = function()
  local output
  local clients = file.access(sdwan_scan_ip_mac_info) and file.readfile(sdwan_scan_ip_mac_info)
  clients = {}
  if output then
    do
      local ip_mac_list = parse_arp_scan_output(output)
      for _, entry in ipairs(ip_mac_list) do
        if entry.ip ~= "0.0.0.0" and entry.ip ~= "" then
          t11 = {ip = entry.ip, mac = entry.mac:lower():gsub(":", ""), accessMode = "wan", hostname = "", online = "online"}
          table.insert(clients, t11)
        end
      end
    end
    local r = get_client_data_by_socket("list") or {}
  end
  do
    for c_mac, info in pairs((r.clients or {})) do
      if info.ip ~= "0.0.0.0" and info.ip ~= "" then
        local t11 = {}
        t11.ip = info.ip
        t11.mac = c_mac:lower():gsub(":", "")
        t11.accessMode = "lan"
        t11.hostname = info.name
        t11.online = info.online and "online" or "offline"
        table.insert(clients, t11)
      end
    end
    local mappings = read_and_parse_sdwan_ip_mapping_info()
    if mappings then
      for _, mapping in ipairs(mappings) do
        for _, client in ipairs(clients) do
          if mapping.mac == client.mac and mapping.virtualIp then
            if has_shell_syntax(client.ip) then
              log.err("Skip virtual IP mapping with shell syntax in client IP")
            else
              local rule_output = get_iptables_nat_rule(mapping.virtualIp)
              local address = parse_first_nat_rule(rule_output)
              if address then
                if address ~= client.ip then
                  local del_rule = string.format("iptables -t nat -D %s -d %s -j DNAT --to-destination %s", sdwan_ip_mapping_chain, shell_arg(mapping.virtualIp), shell_arg(address))
                  os.execute(del_rule)
                  local add_rule = string.format("iptables -t nat -A %s -d %s -j DNAT --to-destination %s", sdwan_ip_mapping_chain, shell_arg(mapping.virtualIp), shell_arg(client.ip))
                  os.execute(add_rule)
                end
              else
                local add_rule = string.format("iptables -t nat -A %s -d %s -j DNAT --to-destination %s", sdwan_ip_mapping_chain, shell_arg(mapping.virtualIp), shell_arg(client.ip))
                os.execute(add_rule)
              end
            end
          end
        end
      end
    end
  end
end
local update_sdwan_ip_mapping_info = function()
  repeat
  until true
  update_virtual_ip_mapping_info()
end
local set_event_cnt = function()
  local c = uci.cursor()
  c:set("mptun", "report", "mptun")
  c:set("mptun", "report", "lo_cnt", 100)
  c:set("mptun", "report", "mplink_cnt", 100)
  c:set("mptun", "report", "cli_cnt", 100)
  c:set("mptun", "report", "con_info_cnt", 100)
  c:commit("mptun")
  file.sync()
end
M.events.astrowarp.periodic_report = {enable = true,
                                      start_report = function()
  set_event_cnt()
  eco.run(report_dev_resource)
  eco.run(get_query_domain_ip)
  eco.run(report_connection_info)
  eco.run(report_terminal_info)
  eco.run(update_sdwan_ip_mapping_info)
end}
return M

