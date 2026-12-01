-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "utils.luac" was compiled with Lua 5.4 --

local cjson = require("cjson")
local file = require("eco.file")
local http = require("eco.http.client")
local log = require("eco.log")
local uci = require("uci")
local socket = require("eco.socket")
local ubus = require("eco.ubus")
local time = require("eco.time")
local math = require("math")
local sys = require("eco.sys")
local dns = require("eco.dns")
local M = {cjson_decode_safe = function(data)
  local status, result = pcall(cjson.decode, data)
  if not status then
    log.err("cjson decode fail:", result)
    return nil
  end
end,
           call_rpc = function(module, method, params)
  local port = get_nginx_port()
  if not port then
    log.err("get nginx port fail")
    return nil
  end
  local url = "http://localhost/rpc"
  if port ~= 80 then
    url = string.format("http://localhost:%d/rpc", port)
  end
  local req = {method = "call",
               params = {"", module, method, params}}
  local resp, err = http.post(url, cjson.encode(req), {headers = {glinet = 1}})
  if not resp then
    log.err("call", module .. "." .. method, "fail:", err)
    return nil
  end
  if resp.code ~= 200 then
    log.err("call", module .. "." .. method, "fail with http code:", resp.code)
    return nil
  end
  if not resp.body then
    log.err("no body response")
    return nil
  end
  log.debug("call_rpc", module, method, resp.body)
  local body = M.cjson_decode_safe(resp.body)
  if type(body) ~= "table" then
    return nil
  end
  return body.result
end,
           set_rpc = function(module, method, params)
  local port = get_nginx_port()
  if not port then
    log.err("get nginx port fail")
    return nil
  end
  local url = "http://localhost/rpc"
  if port ~= 80 then
    url = string.format("http://localhost:%d/rpc", port)
  end
  local req = {method = "call",
               params = {"", module, method, params}}
  local resp, err = http.post(url, cjson.encode(req), {headers = {glinet = 1}})
  if not resp then
    log.err("call", module .. "." .. method, "fail:", err)
    return nil
  end
  if resp.code ~= 200 then
    log.err("call", module .. "." .. method, "fail with http code:", resp.code)
    return nil
  end
  if not resp.body then
    log.err("no body response")
    return nil
  end
  log.debug("call_rpc", module, method, resp.body)
  local body = M.cjson_decode_safe(resp.body)
  if body and body.result ~= nil and type(body.result) == "table" then
    if body.result.err_code and body.result.err_code ~= 0 then
      local t9 = {}
      t9.err_code = body.result.err_code
    end
    t9.err_msg = body.result.err_msg or ""
    return t9
  end
  if body and body.error ~= nil then
    t9 = {}
  end
  t9.err_code = body.error.err_code or CLOUD_ERR_RPC_CALL_FAIL
  t9.err_msg = body.error.err or body.error.message or ""
  return t9
end,
           split = function(str, reps)
  local resultStrList = {}
  string.gsub(str, "[^" .. reps .. "]+", function(w)
    table.insert(resultStrList, w:match("^[%s]*(.-)[%s]*$"))
  end)
  return resultStrList
end,
           file_download = function(url, savepath)
  local resp, err = http.get(url, {body_to_file = savepath})
  if not resp then
    log.err(err)
    return -1
  end
  if resp.code ~= 200 then
    return -1
  end
  return 0
end,
           file_upload = function(filepath)
  if not file.access(filepath) then
    return nil
  end
  local form = http.form()
  local ok, err = form:add_file("file", filepath)
  if not ok then
    log.err(err)
    return nil
  end
  local resp, err = http.post("http://120.78.218.164:8922/api/upload", form)
  if not resp then
    log.err(err)
    return nil
  end
  if resp.code ~= 200 then
    return nil
  end
  return resp.body
end,
           generate_id = function(n)
  local t = {"0",
             "1",
             "2",
             "3",
             "4",
             "5",
             "6",
             "7",
             "8",
             "9",
             "a",
             "b",
             "c",
             "d",
             "e",
             "f",
             "g",
             "h",
             "i",
             "j",
             "k",
             "l",
             "m",
             "n",
             "o",
             "p",
             "q",
             "r",
             "s",
             "t",
             "u",
             "v",
             "w",
             "x",
             "y",
             "z",
             "A",
             "B",
             "C",
             "D",
             "E",
             "F",
             "G",
             "H",
             "I",
             "J",
             "K",
             "L",
             "M",
             "N",
             "O",
             "P",
             "Q",
             "R",
             "S",
             "T",
             "U",
             "V",
             "W",
             "X",
             "Y",
             "Z"}
  local s = {}
  for _ = 1, n do
    s[#s + 1] = t[math.random(#t)]
  end
  return table.concat(s)
end,
           get_snowflake_id = function()
  local twepoch = 852076800
  local worker_id_bits = 5
  local sequence_bits = 12
  local worker_id = 1
  local datacenter_id = 1
  local timestamp = os.time() * 1000
  local id = timestamp - twepoch << worker_id_bits + sequence_bits | datacenter_id << sequence_bits | worker_id << sequence_bits | 0
  return tostring(id)
end,
           get_device_model = function()
  local c = uci.cursor()
  local model = c:get("board_special", "hardware", "model")
  model = model or file.readfile("/proc/gl-hw-info/model", "*l")
  c:close()
  return model
end,
           get_secondwan_support = function()
  local c = uci.cursor()
  local dev = c:get("board_special", "hardware", "secondwan")
  if dev then
    return true
  end
  local hw_info = file.readfile("/proc/gl-hw-info/secondwan", "*l")
  if hw_info and hw_info ~= "" then
    return true
  end
  local proto = c:get("network", "secondwan", "proto")
  return proto ~= nil
end,
           get_device_country_code = function()
  local c = uci.cursor()
  local country_code = c:get("board_special", "hardware", "country_code") or ""
  c:foreach("wireless", "wifi-device", function(s)
    if s.country ~= nil then
      return s.country
    end
  end)
  return ""
end,
           get_routes = function()
  local routes = {}
  for l in io.lines("/proc/net/route") do
    local fields = {}
    for field in l:gmatch("%S+") do
      fields[#fields + 1] = field
    end
    if fields[1] ~= "Iface" then
      local dest = tonumber(fields[2], 16)
      local nexthop = tonumber(fields[3], 16)
      local flags = tonumber(fields[4], 16)
      local mask = tonumber(fields[8], 16)
      if flags % 2 == 1 then
        local t12 = {}
        t12.destination = string.format("%s/%d", socket.inet_ntoa(dest), mask2bits(mask))
        t12.nexthop = socket.inet_ntoa(nexthop)
        t12.metric = tonumber(fields[7])
        t12.iface = fields[1]
        routes[#routes + 1] = t12
      end
    end
  end
  return routes
end,
           get_modem_version = function()
  local pkg_path = "/usr/lib/opkg/info/"
  if file.access(pkg_path .. "gl-sdk4-modem.list") then
    return MODEM_V1
  end
  if file.access(pkg_path .. "gl-sdk4-cellular.list") then
    return MODEM_V2
  end
  return nil
end,
           get_modems = function()
  local resp = M.call_rpc("modem", "get_info")
  if not resp then
    return nil
  end
  local modems = resp.modems or {}
  for _, modem in ipairs(modems) do
    if modem.type == 0 then
      return {modem}
    end
  end
  return nil
end,
           unique = function(data, value)
  for _, v in ipairs(data) do
    if v == value then
      return
    end
  end
  data[#data + 1] = value
end,
           sort_dns = function(data)
  table.sort(data)
  return table.concat(data, ",")
end,
           get_iface_ip = function(iface)
  local s = ubus.call("network.interface." .. iface, "status") or {}
  local address = s.up and s["ipv4-address"]
  if address and #address > 0 then
    return address[1].address
  end
  return nil
end,
           get_current_time = function()
  local current_time = math.ceil(time.now() * 1000)
  return current_time
end,
           get_modem_bus = function()
  local bus = sys.sh(". /lib/functions/modem.sh && get_modem_bus")
  if bus then
    return bus
  end
  return nil
end,
           get_modem_interface = function()
  local build_in = M.get_modem_bus() or ""
  local build_in, bus = build_in:gsub("[\r\n]+", "")
  if (not build_in) then
    return nil
  end
  local pos = string.find(build_in, ":")
  if pos then
    bus = string.sub(build_in, 1, pos - 1)
  else
    if string.find(build_in, "[.-]") then
      bus = string.gsub(build_in, "[.-]", "_")
    end
  end
  return bus
end,
           get_interface_online = function(iface)
  local status_v4, status_v6
  local interface_online_status = M.call_rpc("kmwan", "get_status")
  if interface_online_status and interface_online_status.interfaces then
    for _, online in ipairs(interface_online_status.interfaces) do
      if online.interface == iface then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
        break
      end
    end
  end
  if status_v4 == 0 or status_v6 == 0 then
    return 0
  end
  return 1
end,
           send_link_change = function()
  local link = get_current_link()
  if not link then return end
  local c = uci.cursor()
  local local_link = c:get("gl-cloud", "@cloud[0]", "link")
  if not local_link or (local_link == "") then
    c:set("gl-cloud", "@cloud[0]", "link", link)
    c:commit("gl-cloud")
    return
  end
  if local_link ~= link then
    ubus.call("gl-cloud", "subscribe_events_notify", {type = "system/uplink_type_switch", data = {source = local_link, target = link}})
    c:set("gl-cloud", "@cloud[0]", "link", link)
    c:commit("gl-cloud")
  end
end,
           table_contains = function(table, element)
  for _, value in pairs(table) do
    if value == element then
      return true
    end
  end
  return false
end,
           device_has_mcu = function()
  local mcu = ubus.call("mcu", "version")
  if mcu and mcu.version then
    return true
  end
  return false
end,
           network_mode_is_router = function()
  local c = uci.cursor()
  local network_mode = c:get("glconfig", "general", "mode") or ""
  if network_mode == "router" or network_mode == "" then
    return true
  end
  return false
end,
           network_mode_is_ippt = function()
  local c = uci.cursor()
  local network_mode = c:get("glconfig", "general", "mode") or ""
  if network_mode == "passthrough" or network_mode == "" then
    return true
  end
  return false
end,
           get_current_sim_slot = function(bus)
  local cellular_status = M.call_rpc("modem", "get_cellular_status")
  if not cellular_status or (type(cellular_status.modems) ~= "table") then
    return nil
  end
  local status = cellular_status.modems[1]
  return tonumber(status.current_sim_slot)
end,
           get_sim_active_status = function(bus)
  local active = false
  local status_v4, status_v6
  local modem_online = M.call_rpc("kmwan", "get_config")
  local modem_online_status = M.call_rpc("kmwan", "get_status")
  local modem_up = ubus.call("network.interface." .. bus, "status") or {}
  modem_up = modem_up.up or false
  local modem6_up = ubus.call("network.interface." .. bus .. "_6", "status") or {}
  modem6_up = modem6_up.up or false
  if not modem_online or not modem_online_status then
    return active
  end
  if modem_online_status.interfaces then
    for _, online in ipairs(modem_online_status.interfaces) do
      if online.interface == bus then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if modem_online.interfaces then
    for _, mode in ipairs(modem_online.interfaces) do
      if mode.interface == bus then
        if mode.enable_check == true then
          if mode.track_proto == IPV4_ONLY then
            if status_v4 == ONLINE then
              if not true then
                active = false
              end
            end
          elseif mode.track_proto == IPV6_ONLY then
            if status_v6 == ONLINE then
              if not true then active = false end
            end
          elseif mode.track_proto == IPV4_AND_IPV6 then
            if status_v4 == ONLINE then
              if status_v6 == ONLINE then
                if not true then
                  active = false
                end
              end
            end
          end
        end
      end
    end
  end
  return active
end,
           bus_slot_to_interface_name = function(bus, slot, len)
  if bus == nil or slot == nil or len == nil then
    return -1, nil
  end
  if slot <= 0 or len <= 0 then
    return -1, nil
  end
  if len < 8 then
    return -1, nil
  end
  if string.lower(bus) == "cpu" then
    do
      local section = "modem_cpu"
      if len <= #section then
        return -1, nil
      end
      return 0, section
    end
  end
  do
    local prefix = "modem_"
    local remaining = len - #prefix - 1
    if remaining <= 0 then
      return -1, nil
    end
    local result = {}
    for i = 1, #bus do
      if remaining > #result and ch ~= ":" then
        if ch == "." or ch == "-" then
          table.insert(result, "_")
        else
          table.insert(result, string.lower(ch))
        end
      end
    end
    local section = prefix .. table.concat(result)
    local slot_str = string.format("_s%d", slot)
    if len <= #section + #slot_str then
      return -1, nil
    end
    section = section .. slot_str
    return 0, section
  end
end,
           get_iccids_info = function()
  local iccids = {}
  local in_slot, ext_slot, in_bus, ext_bus, ret
  local cellular_status = M.call_rpc("modem", "get_cellular_status")
  if cellular_status and type(cellular_status.modems) == "table" then
    for i, status in ipairs(cellular_status.modems) do
      if i == 1 then
        in_slot = tonumber(status.current_sim_slot) or 1
        in_bus = string.format("modem_%s", status.bus)
      elseif i == 2 then
        ext_slot = tonumber(status.current_sim_slot) or 1
        ext_bus, ret = M.bus_slot_to_interface_name(status.bus, ext_slot, 16)
        if ret ~= 0 then
          ext_bus = ""
        end
      end
    end
    local sim_info = M.call_rpc("modem", "get_sim_info")
    if sim_info and type(sim_info.sims) == "table" then
      for i, v in ipairs(sim_info.sims) do
        if v.iccid then
          local iccid = {id = i,
                                 value = v.iccid}
          if i == in_slot then
            iccid.link = true
            iccid.active = M.get_sim_active_status(in_bus)
          elseif i == 3 then
            if iccid.value ~= "" then
              iccid.link = true
              iccid.active = M.get_sim_active_status(ext_bus)
            end
          else
            iccid.link = false
            iccid.active = false
          end
          iccids[i] = iccid
        end
      end
    end
  end
  return iccids
end,
           get_alive_msg = function(features)
  local c = uci.cursor()
  local alive_info = {}
  if features.wifi == true and resp then
    do
      for _, device in ipairs(resp.res) do
        for _, iface in ipairs(device.ifaces) do
          if (device.band == "2G") and not iface.guest and not iface.iot then
            alive_info.ssid = c:get("wireless", iface.name, "ssid") or ""
            alive_info.bssid_2g = c:get("wireless", iface.name, "macaddr") or ""
          end
          if (device.band == "5G") and not iface.guest and not iface.iot then
            alive_info.ssid5g = c:get("wireless", iface.name, "ssid") or ""
            alive_info.bssid_5g = c:get("wireless", iface.name, "macaddr") or ""
          end
        end
      end
    end
  end
  if features.lan == true then
    local lan_ip = c:get("network", "lan", "ipaddr") or "192.168.8.1"
    alive_info.lan_ip = lan_ip
    local guest_ip = c:get("network", "guest", "ipaddr") or "192.168.9.1"
    alive_info.guest_ip = guest_ip
    local iot_ip = c:get("network", "iot", "ipaddr") or "192.168.10.1"
    do
      alive_info.iot_ip = iot_ip
    end
  end
  if features.wan == true then
    do
      local wan_device = c:get("network", "wan", "device")
      if wan_device then
        local wan_ip = sys.sh("ip addr show " .. wan_device .. "| grep 'inet ' | awk '{print $2}' | cut -d/ -f1")
        alive_info.wan_ip = wan_ip:match("^%s*(.-)%s*$") or ""
      else
        alive_info.wan_ip = ""
      end
    end
    local err = "http://tool.gl-inet.com/ip"
    local public_ip, err = http.get(err)
    if public_ip and public_ip.body then
    end
    do
      alive_info.public_ip = public_ip.body
    else
      log.debug("public ip err: ", err)
      alive_info.public_ip = ""
    end
    local board_info_model = ubus.call("system", "board")
    local network_mode = board_info_model.model or ""
    alive_info.board_info_model = network_mode
    network_mode = c:get("glconfig", "general", "mode") or ""
    alive_info.network_mode = network_mode
    local modem_type = M.get_modem_version()
    if modem_type == MODEM_V1 then
      local modems = M.get_modems()
      alive_info.modems = modems and modems or ""
      if modems then
        local modem_version = {}
        local modem_imei
        for _, v in ipairs(modems) do
          if v.imei then
            modem_imei = v.imei
          end
          if v.version then
            modem_version[#modem_version + 1] = v.version
          end
        end
        alive_info.modem_version = modem_version and modem_version or ""
        alive_info.modem_imei = modem_imei and modem_imei or ""
      end
    elseif modem_type == MODEM_V2 then
      local in_slot = "1"
      local cellular_status = M.call_rpc("modem", "get_cellular_status")
      if cellular_status then
        if type(cellular_status.modems) == "table" then
          if cellular_status.modems[1] then
            if cellular_status.modems[1].current_sim_slot then
              in_slot = cellular_status.modems[1].current_sim_slot
            end
          end
        end
      end
      local cellular_info = M.call_rpc("modem", "get_cellular_info")
      if cellular_info and cellular_info.modems and type(cellular_info.modems) == "table" then
        for _, modem in ipairs(cellular_info.modems) do
          if modem.type == 0 then
            alive_info.modem_version = modem.version or ""
            if type(modem.imei) == "table" then
              for _, v in ipairs(modem.imei) do
                if v.slot == in_slot then
                  alive_info.modem_imei = v.imei or ""
                end
              end
            end
          end
        end
      end
      alive_info.iccid = M.get_iccids_info()
    end
    local reboot_flag = c:get("glconfig", "cloud", "reboot_flag") or ""
    alive_info.reboot_flag = reboot_flag
    local routes = M.get_routes() or ""
    alive_info.routes = routes
    local firmware_type = file.readfile("/etc/firmware_type", "*l")
    alive_info.firmware_type = firmware_type and firmware_type or ""
    if firmware_type == "2b" then
      local templete = c:get("gl-cloud", "@cloud[0]", "templete") or 0
      alive_info.templete = templete
    end
    local rtty_ssh = c:get("rtty", "general", "ssh_en") or ""
    alive_info.rtty_ssh = rtty_ssh
    local rtty_web = c:get("rtty", "general", "web_en") or ""
    alive_info.rtty_web = rtty_web
    local s2s = tonumber(c:get("gl_s2s", "global", "enable") or "0")
    alive_info.s2s = s2s
    return alive_info
  end
end,
           update_alive_info = function(alive_info)
  local c = uci.cursor()
  local pkg_path = "/usr/lib/opkg/info/"
  if file.access(pkg_path .. "gl-sdk4-lan.list") then
    local lan_ip = c:get("network", "lan", "ipaddr") or "192.168.8.1"
    alive_info.lan_ip = lan_ip
    local guest_ip = c:get("network", "guest", "ipaddr") or "192.168.9.1"
    alive_info.guest_ip = guest_ip
    local iot_ip = c:get("network", "iot", "ipaddr") or "192.168.9.1"
    do
      alive_info.iot_ip = iot_ip
    end
    local modem_type = c:get("gl_s2s", "global", "enable") or "0"
  end
  do
    local s2s = tonumber(modem_type)
    alive_info.s2s = s2s
    modem_type = M.get_modem_version()
    if modem_type == MODEM_V1 then
      local modems = M.get_modems()
      alive_info.modems = modems and modems or ""
      if modems then
        local modem_version = {}
        local modem_imei
        for _, v in ipairs(modems) do
          if v.imei then
            modem_imei = v.imei
          end
          if v.version then
            modem_version[#modem_version + 1] = v.version
          end
        end
        alive_info.modem_version = modem_version and modem_version or ""
        alive_info.modem_imei = modem_imei and modem_imei or ""
      end
    elseif modem_type == MODEM_V2 then
      local in_slot = "1"
      local cellular_status = M.call_rpc("modem", "get_cellular_status")
      if cellular_status then
        if type(cellular_status.modems) == "table" then
          if cellular_status.modems[1] then
            if cellular_status.modems[1].current_sim_slot then
              in_slot = cellular_status.modems[1].current_sim_slot
            end
          end
        end
      end
      local cellular_info = M.call_rpc("modem", "get_cellular_info")
      if cellular_info and cellular_info.modems and type(cellular_info.modems) == "table" then
        for _, modem in ipairs(cellular_info.modems) do
          if modem.type == 0 then
            alive_info.modem_version = modem.version or ""
            if type(modem.imei) == "table" then
              for _, v in ipairs(modem.imei) do
                if v.slot == in_slot then
                  alive_info.modem_imei = v.imei or ""
                end
              end
            end
          end
        end
      end
      alive_info.iccid = M.get_iccids_info()
    end
    return alive_info
  end
end,
           get_device_type = function(model)
  local ret = "router"
  if model == "s200" then
    ret = "iot"
  end
  return ret
end,
           device_is_2b = function()
  return file.readfile("/etc/firmware_type", "*l") == "2b"
end,
           dpi_support = function()
  local version = ubus.call("gl-dpi", "version") or {}
  return version.version and version.version ~= ""
end,
           check_sdwan_enable = function()
  local c = uci.cursor()
  if c:get("mptun", "global", "enable") == "1" then
    return true
  end
  return false
end,
           stop_sdwan = function()
  local c = uci.cursor()
  sys.exec("/etc/init.d/mptun", "stop")
  sys.exec("/etc/init.d/mpifd", "stop")
  c:set("mptun", "global", "enable", "0")
  c:commit("mptun")
end}
return M
-- [nested proto at depth 1] --
function ()  -- ?:25
  local conf = file.readfile("/etc/nginx/conf.d/gl.conf") or ""
  local port = conf:match("listen (%d+);")
  return port and tonumber(port)
end
-- [nested proto at depth 1] --
function (mask)  -- ?:268
  local bits = 0
  while mask > 0 do
    mask = mask >> 1
    bits = bits + 1
  end
  return bits
end
-- [nested proto at depth 1] --
function ()  -- ?:419
  local modem
  local iface_to_feature = {wan = "ethernet1", secondwan = "ethernet2", wwan = "repeater", tethering = "tethering"}
  local bus = M.get_modem_interface()
  if bus then
    modem = "modem" .. bus
  end
  if modem then
    iface_to_feature[modem] = "modem"
  end
  local c = uci.cursor()
  local cloud_server = c:get("gl-cloud", "@cloud[0]", "server")
  if not cloud_server then
    return nil
  end
  local answers = dns.query(cloud_server)
  local cloud_ip
  for _, a in ipairs((answers or {})) do
    if a.type == dns.TYPE_A then
      cloud_ip = a.address
    end
  end
  if not cloud_ip then
    return nil
  end
  local device_cmd = "ip route get " .. cloud_ip .. "| grep " .. cloud_ip .. "| awk '/dev/ {for(i=2;i<=NF;i++) if($i ~ /^dev$/) print $(i+1); exit}'"
  local cloud_device = sys.sh(device_cmd)
  if not cloud_device then
    return nil
  end
  cloud_device = cloud_device:gsub("[\r\n]+", "")
  for iface, feature in pairs(iface_to_feature) do
    local device = ubus.call("network.interface." .. iface, "status") or {}
    device = device.l3_device
    if device then
      if cloud_device == device then
        return feature
      end
    end
  end
end

