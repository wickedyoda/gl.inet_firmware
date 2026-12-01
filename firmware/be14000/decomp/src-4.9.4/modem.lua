-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "modem.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local file = require("eco.file")
local time = require("eco.time")
local log = require("eco.log")
local cjson = require("cjson")
local sys = require("eco.sys")
local M = {attributes = {},
           commands = {},
           events = {}}
local modem_current_status = {Connected = 0,
                              Connecting = 1,
                              Disconnect = 2}
local ERROR_CODE_INVALID_PARAMETER = 7
local ERROR_CODE_RPC_ERROR = 10
local IPV4_ONLY = 0
local IPV6_ONLY = 1
local IPV4_AND_IPV6 = 2
local ONLINE = 0
local OFFLINE = 1
local DUAL_SLOT = 1
local SINGLE_SLOT = 0
local SLOT_1 = 1
local SLOT_2 = 2
local SIM_PUK = 5
local SIM_ERR = 4
local SIM_READY = 3
local SIM_PIN, SOURCE_SLOT = 2
local IPV4V6_TYPE = 0
local IPV4_TYPE = 1
local IPV6_TYPE = 2
local DELAY_5MIN = 300
local DELAY_1MIN = 60
local DELAY_30S = 30
local DELAY_5S = 5
local RETRY_3_TIMER = 3
local PERCENTAGE_90 = 0.9
local OLD_SIM_STATUS, NEW_SIM_STATUS = SIM_ERR
local LOCK_CARD_INFO = {}
local BUILD_IN_MODEM
local LOCK_REPORT_AGAIN = true
local SWITCH_SLOT_EVENT_FILE = "/etc/gl_slot_switch_event/switch_to_target_slot"
local TRAFFIC_SLOT1_RESET_EVENT_FILE = "/etc/gl_slot_switch_event/traffic_reset_slot1"
local TRAFFIC_SLOT2_RESET_EVENT_FILE = "/etc/gl_slot_switch_event/traffic_reset_slot2"
local sim1_5min_timer_flag = 0
local sim1_1min_timer_flag = 0
local sim2_1min_timer_flag = 0
local sim2_5min_timer_flag = 0
local sim1_1min_frist_flag = false
local sim1_5min_frist_flag = false
local sim2_1min_frist_flag = false
local sim2_5min_frist_flag, sim1_tmr = false
function M.get_modem_bus()
  local bus
  bus = sys.sh(". /lib/functions/modem.sh && get_modem_bus") or ""
  if bus and type(bus) == "string" then
    return string.gsub(bus, "\n", "")
  end
  return nil
end
local get_traffic_threshold = function()
  local bus = M.get_modem_bus()
  if not bus then return nil end
  bus = bus:gsub("\n", "")
  t4 = {bus = bus}
  local config = utils.call_rpc("modem", "get_traffic_config", t4)
  local sim1_threshold, sim2_threshold
  if config then
    local sim1_config = config.sim1_limit
    if sim1_config then
      if not config.sim1_limit.threshold then sim1_threshold = "" end
    end
    local sim2_config = config.sim2_limit
    if sim2_config then
      if not config.sim2_limit.threshold then sim2_threshold = "" end
    end
  end
  return sim1_threshold, sim2_threshold
end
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
M.attributes.modem = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  local network_is_ippt = utils.network_mode_is_ippt()
  if network_is_router ~= true and network_is_ippt ~= true then
    return nil
  end
  local status_v4, status_v6, bus_status
  local default_sim_config = {}
  default_sim_config.device = ""
  default_sim_config.apn = ""
  default_sim_config.auth = "NONE"
  default_sim_config.threshold = ""
  default_sim_config.ip_type = IPV4_TYPE
  default_sim_config.band_enabled = false
  default_sim_config.roaming = true
  default_sim_config.band_filter_mode = 1
  default_sim_config.protocol = "qcm"
  local modem = {}
  local t7 = {}
  t7.sim_config = {}
  modem.slot_config = t7
  modem.sim_card = {}
  t7 = {}
  t7.ip = ""
  t7.dns = {}
  t7.gateway = ""
  t7.netmask = ""
  modem.ipv6 = t7
  local t7 = {}
  t7.ip = ""
  t7.dns = ""
  t7.gateway = ""
  t7.netmask = {}
  modem.ipv4 = t7
  modem.online = OFFLINE
  modem.exist_sim_card = false
  modem_status = utils.call_rpc("modem", "get_status")
  if not modem_status or (type(modem_status.modems) ~= "table") then
    return ERROR_CODE_RPC_ERROR
  end
  local status = modem_status.modems[1]
  if not status then
    return ERROR_CODE_RPC_ERROR
  end
  local bus = status.bus
  if not bus then
    return ERROR_CODE_RPC_ERROR
  end
  local sim_card = status.simcard
  if type(sim_card) == "table" then
    modem.sim_card = sim_card
    modem.sim_card.rssi = ""
    if type(modem.sim_card.signal) ~= "table" then
      modem.sim_card.signal = {}
    end
    modem.sim_card.signal.ul_bandwidth = ""
    modem.sim_card.signal.band_mode = ""
    modem.sim_card.signal.dl_bandwidth = ""
    modem.sim_card.signal.id = ""
    modem.sim_card.signal.band = 0
  end
  local sim_network = status.network
  if type(sim_network) == "table" then
    if type(sim_network.ipv4) == "table" then
      modem.ipv4 = sim_network.ipv4
    end
    if type(sim_network.ipv6) == "table" then
      modem.ipv6 = sim_network.ipv6
    end
    if type(sim_network.status) == "number" then
      modem.status = sim_network.status
    else
      modem.status = modem_current_status.Disconnect
    end
  end
  t15 = {}
  t15.bus = bus
  local modem_cells = utils.call_rpc("modem", "get_cells_info", t15)
  if modem_cells and type(modem_cells.cells) then
    for _, v in ipairs(modem_cells.cells) do
      if v.type == "servingcell" then
        if type(modem.sim_card.signal) ~= "table" then
          modem.sim_card.signal = {}
        end
        modem.sim_card.signal.band_mode = v.mode or ""
        modem.sim_card.signal.band = v.band or 0
        modem.sim_card.signal.dl_bandwidth = v.dl_bandwidth or ""
        modem.sim_card.signal.ul_bandwidth = v.ul_bandwidth or ""
        modem.sim_card.signal.id = v.id or ""
      end
    end
  end
  t16 = {bus = bus}
  local modem_config = utils.call_rpc("modem", "get_slot_config", t16)
  if type(modem_config) == "table" then
    modem.slot_config = modem_config
    if modem.status then
      modem.slot_config.modem_enabled = true
    else
      modem.slot_config.modem_enabled = false
    end
    if modem.slot_config.enable_timing ~= nil then
      modem.slot_config.timing_enabled = modem.slot_config.enable_timing
      modem.slot_config.enable_timing = nil
    end
    if modem.slot_config.enable_switch ~= nil then
      modem.slot_config.switch_enabled = modem.slot_config.enable_switch
      modem.slot_config.enable_switch = nil
    end
    if type(modem.slot_config.hour) == "string" and type(modem.slot_config.min) == "string" then
      modem.slot_config.switch_time = modem.slot_config.hour .. ":" .. modem.slot_config.min
    else
      modem.slot_config.switch_time = "03:00"
    end
  end
  if type(sim_card) ~= "table" or type(sim_card.iccid) ~= "string" then
    return modem
  end
  local current_sim_config = utils.call_rpc("modem", "get_sim_config", {bus = bus, iccid = sim_card.iccid})
  local sim2_threshold = current_sim_config
  if type(sim2_threshold) ~= "table" then
    return modem
  end
  modem.exist_sim_card = true
  local sim1_threshold, sim2_threshold = get_traffic_threshold()
  if status.current_sim == "1" then
    current_sim_config.threshold = sim1_threshold
  end
  if status.current_sim == "2" then
    current_sim_config.threshold = sim2_threshold
  end
  if type(current_sim_config) == "table" then
    if not current_sim_config.auth then
      current_sim_config.auth = "NONE"
    end
    if not current_sim_config.band_filter_mode then
      current_sim_config.band_filter_mode = 1
    end
    if current_sim_config.band_enable ~= nil then
      current_sim_config.band_enabled = current_sim_config.band_enable
      current_sim_config.band_enable = nil
    end
    if current_sim_config.ttl_ipv6 ~= nil then
      current_sim_config.hl = current_sim_config.ttl_ipv6
      current_sim_config.ttl_ipv6 = nil
    end
    if (type(current_sim_config.ip_type) ~= "number" or current_sim_config.ip_type ~= IPV6_TYPE) and current_sim_config.ip_type ~= IPV4V6_TYPE then
      current_sim_config.ip_type = IPV4_TYPE
    end
    modem.slot_config.sim_config = current_sim_config
  else
    modem.slot_config.sim_config = default_sim_config
  end
  modem.slot_config.main_sim = status.current_sim
  local modem_online = utils.call_rpc("kmwan", "get_config")
  local modem_online_status = utils.call_rpc("kmwan", "get_status")
  local pos = string.find(bus, ":")
  if pos then
    bus_status = string.sub(bus, 1, pos - 1)
  end
  bus_status = string.gsub(bus, "[.-]", "_")
  local modem_up = ubus.call("network.interface.modem_" .. bus_status, "status") or {}
  modem_up = modem_up.up or false
  local modem6_up = ubus.call("network.interface.modem_" .. bus_status .. "_6", "status") or {}
  modem6_up = modem6_up.up or false
  if not modem_online or not modem_online_status then
    return ERROR_CODE_RPC_ERROR
  end
  if modem_online_status.interfaces then
    for _, online in ipairs(modem_online_status.interfaces) do
      if online.interface == "modem_" .. bus_status then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if modem_online.interfaces then
    for _, mode in ipairs(modem_online.interfaces) do
      if mode.interface == "modem_" .. bus_status then
        if mode.enable_check == true then
          if mode.track_proto == IPV4_ONLY then
            modem.online = status_v4 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV6_ONLY then
            modem.online = status_v6 == ONLINE and ONLINE or OFFLINE
          elseif mode.track_proto == IPV4_AND_IPV6 then
            modem.online = (status_v4 == ONLINE and status_v6 == ONLINE) and ONLINE or OFFLINE
          end
        elseif modem_up ~= true then
        else
          modem.online = ONLINE
        end
      end
    end
    if modem_up == false and modem6_up == false then
      modem.online = ""
    end
  end
  return modem
end,
                      set_callback = function(values)
  if not values and (type(values) ~= "table") then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local network_is_router = utils.network_mode_is_router()
  local network_is_ippt = utils.network_mode_is_ippt()
  if network_is_router ~= true and network_is_ippt ~= true then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local bus = M.get_modem_bus()
  if bus == nil then
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
  local modem_status = utils.call_rpc("modem", "get_status")
  if not modem_status or (type(modem_status.modems) ~= "table") then
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
  local status = modem_status.modems[1]
  if not status then
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
  local sim_card = status.simcard
  if type(values.sim_card) == "table" and type(sim_card.iccid) == "string" and type(values.sim_card.pin_code) == "string" then
    do
      local pin_data = {bus = bus,
                            iccid = sim_card.iccid,
                            pin_code = values.sim_card.pin_code}
      local resp = utils.call_rpc("modem", "set_sim_pin_code", pin_data)
      if resp == nil then
        return ERROR_CODE_RPC_ERROR
      end
    end
  end
  if values.slot_config == nil then
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
  do
    local real_sim_config = values.slot_config.sim_config
    if type(real_sim_config) == "table" then
      local current_sim_config = utils.call_rpc("modem", "get_sim_config", {bus = bus, iccid = sim_card.iccid})
      local config_data = {bus = bus,
                               iccid = sim_card.iccid,
                               config = {}}
      if real_sim_config.band_enabled ~= nil then
        real_sim_config.band_enable = real_sim_config.band_enabled
        real_sim_config.band_enabled = nil
      end
      if real_sim_config.hl ~= nil then
        real_sim_config.ttl_ipv6 = real_sim_config.hl
        real_sim_config.hl = nil
      end
      if type(real_sim_config.band_info) == "table" then
        real_sim_config.band_list = real_sim_config.band_info
        real_sim_config.band_info = nil
      end
      M.compareAndUpdate(current_sim_config, real_sim_config)
      config_data.config = current_sim_config
      local reslut = utils.call_rpc("modem", "set_sim_config", config_data)
      if reslut == nil then
        return ERROR_CODE_RPC_ERROR
      end
    end
    t11 = {bus = bus}
    local cur_config = utils.call_rpc("modem", "get_slot_config", t11)
    if type(cur_config) ~= "table" then
      return 0
    end
    cur_config.sim1 = nil
    cur_config.apn = nil
    cur_config.current_sim = nil
    cur_config.bus = bus
    local minute = values.slot_config.switch_time
    if type(values.slot_config.switch_time) == "string" then
      local hour, minute = values.slot_config.switch_time:match("^(%d?%d):(%d%d)$")
      if hour and minute then
        local i_hour = tonumber(hour)
        local i_minute = tonumber(minute)
        if i_hour >= 0 and i_hour <= 23 and i_minute >= 0 and i_minute <= 59 then
          values.slot_config.switch_time = nil
          values.slot_config.hour = hour
          values.slot_config.min = minute
        end
      end
    end
    M.compareAndUpdate(cur_config, values.slot_config)
    if values.slot_config.timing_enabled ~= nil then
      cur_config.enable_timing = values.slot_config.timing_enabled
      values.slot_config.timing_enabled = nil
    end
    if values.slot_config.switch_enabled ~= nil then
      cur_config.enable_switch = values.slot_config.switch_enabled
      values.slot_config.switch_enabled = nil
    end
    cur_config.current_sim = cur_config.main_sim
    local reslut = utils.call_rpc("modem", "set_slot_config", cur_config)
    if reslut == nil then
      return ERROR_CODE_RPC_ERROR
    end
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
end}
M.commands.modem = {get_band_info = function()
  local bus = M.get_modem_bus()
  local t4 = {}
  t4.bus = bus
  local profile = utils.call_rpc("modem", "get_profile_list", t4)
  if not profile or not profile.band_info then
    return ERROR_CODE_RPC_ERROR
  end
  return profile.band_info
end,
                    set_auto_connect = function(value)
  if not value or not value.modem.set_auto_connect then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("modem", "set_auto_connect", value.modem.set_auto_connect)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                    set_connect = function(value)
  local config
  local modem = M.attributes.modem.get_callback()
  if not modem or (type(modem.slot_config) ~= "table") then
    return ERROR_CODE_RPC_ERROR
  end
  if modem.slot_config.current_sim == "2" then
    config = modem.slot_config.sim2_config
    if config.hl ~= nil then
      config.ttl_ipv6 = config.hl
      config.hl = nil
    end
  elseif config.hl ~= nil then
    config.ttl_ipv6 = config.hl
    config.hl = nil
  end
  local params = {bus = modem.bus,
                  mode = 0,
                  config = config}
  local resp = utils.call_rpc("modem", "set_connect", params)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                    disconnect = function(value)
  if not value or not value.modem.disconnect then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local resp = utils.call_rpc("modem", "disconnect", value.modem.disconnect)
  if resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end,
                    get_signals = function(value)
  local resp = utils.call_rpc("modem", "get_signals", value.get_signals)
  if resp then
    return resp
  elseif resp == nil then
    return ERROR_CODE_RPC_ERROR
  end
end}
local get_slot_type = function()
  local model = utils.get_device_model() or ""
  if model == "" then
    return nil
  end
  if model == "x3000" or model == "xe3000" or model == "x2000" then
    return DUAL_SLOT
  end
  return SINGLE_SLOT
end
local get_slot_id = function()
  if (not modem_bus) then
    return nil
  end
  local get_slot_cmd = string.format("gl_modem -B %s AT AT+QUIMSLOT? 2>/dev/null", modem_bus)
  local data = sys.sh(get_slot_cmd) or ""
  local quimslot_prefix
  for line in data:gmatch("[^\r\n]+") do
    if line:match("+QUIMSLOT:") then
      quimslot_prefix = line
      break
    end
  end
  if not quimslot_prefix then
    return nil
  end
  local slot_id = string.match(quimslot_prefix, "%d+")
  if slot_id then
    log.debug("slot_id: " .. slot_id)
    return tonumber(slot_id)
  end
  return nil
end
local get_sim_iccid = function()
  if modem_bus == nil then
    modem_bus = M.get_modem_bus()
    return nil
  end
  local get_sim_iccid_cmd = string.format("gl_modem -B %s AT AT+ICCID | grep '+ICCID:' | tr -cd '0-9'", modem_bus)
  local reslut, err = sys.exec("/bin/sh", "-c", get_sim_iccid_cmd)
  if not reslut then
    log.err("exec cmd", get_sim_iccid_cmd, "fail:", err)
    return nil
  end
  local sim_iccid = reslut:read_stdout("*a", 1)
  if sim_iccid and sim_iccid ~= "" then
    return sim_iccid
  end
  return nil
end
local get_sim_iccid_timer = function(value)
  if type(value) ~= "table" then
    t1 = {cardinality = 1,
            frequency = 1}
    value = t1
  end
  local cardinality = 1
  if type(value.cardinality) == "number" then
    local frequency = type(value.cardinality) == "number" or value.cardinality > -1 or value.cardinality
  end
  frequency = 1
  if type(value.frequency) == "number" then
    local iccid = type(value.frequency) == "number" or value.frequency >= 1 or value.frequency
  end
  iccid = nil
  for _ = 1, frequency do
    iccid = get_sim_iccid()
    if iccid ~= nil then
      return iccid
    end
    time.sleep(cardinality)
  end
  iccid = iccid or file.readfile(iccid_path, "*l") or ""
  return iccid
end
local get_sim_carrier = function()
  if modem_bus == nil then
    modem_bus = M.get_modem_bus()
    return nil
  end
  local get_sim_carrier_cmd = string.format("gl_modem -B 0001:01:00.0 AT AT+COPS? | grep '+COPS:' | grep ',' | cut -d ',' -f 3 | tr -d '\"' 2>/dev/null", modem_bus)
  local reslut, err = sys.exec("/bin/sh", "-c", get_sim_carrier_cmd)
  if not reslut then
    log.err("exec cmd", get_sim_carrier_cmd, "fail:", err)
    return nil
  end
  local sim_carrier = reslut:read_stdout("*a", 1)
  if sim_carrier and sim_carrier ~= "" then
    return sim_carrier
  end
  return nil
end
local get_sim_carrier_timer = function(value)
  if type(value) ~= "table" then
    t1 = {cardinality = 1,
            frequency = 1}
    value = t1
  end
  local cardinality = 1
  if type(value.cardinality) == "number" then
    local frequency = type(value.cardinality) == "number" or value.cardinality > -1 or value.cardinality
  end
  frequency = 1
  if type(value.frequency) == "number" then
    local carrier = type(value.frequency) == "number" or value.frequency >= 1 or value.frequency
  end
  carrier = nil
  for _ = 1, frequency do
    carrier = get_sim_carrier()
    if carrier ~= nil then
      return carrier
    end
    time.sleep(cardinality)
  end
  carrier = carrier or file.readfile(carrier_path, "*l") or ""
  return carrier
end
local get_sim_status = function()
  if (not modem_bus) then
    return nil
  end
  local get_cpin_cmd = string.format("gl_modem -B %s AT AT+CPIN? 2>/dev/null", modem_bus)
  local data = sys.sh(get_cpin_cmd) or ""
  local cpin_prefix
  for line in data:gmatch("[^\r\n]+") do
    if line:match("+CPIN:") then
      cpin_prefix = line
      break
    end
  end
  if not cpin_prefix then
    return SIM_ERR
  end
  if cpin_prefix:find("READY") then
    return SIM_READY
  end
  if cpin_prefix:find("PIN") then
    return SIM_PIN
  end
  if cpin_prefix:find("PUK") then
    return SIM_PUK
  else
    return SIM_ERR
  end
  return nil
end
local build_in_model = function()
  if file.access("/proc/gl-hw-info/build-in-modem") then
    BUILD_IN_MODEM = 1
  else
    BUILD_IN_MODEM = 0
  end
  return
end
M.events.modem = {}
M.events.modem.card_switch = {enable = true,
                              set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_switch.enable = value.enable
  end
  return 0
end,
                              get_events_data = function()
  local data = {}
  if SOURCE_SLOT == SLOT_1 then
    data.source = "SIM1"
  else
    data.source = "SIM2"
  end
  if TARGET_SLOT == SLOT_1 then
    data.target = "SIM1"
  else
    data.target = "SIM2"
  end
  local timer = {cardinality = DELAY_5S,
                 frequency = RETRY_3_TIMER}
  data.iccid = get_sim_iccid_timer(timer)
  data.networkOperator = get_sim_carrier_timer(timer)
  local msg = {data = data,
               type = "modem/card_switch"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
M.events.modem.card_connection = {enable = true,
                                  set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_connection.enable = value.enable
  end
  return 0
end,
                                  get_events_data = function()
  local bus = M.get_modem_bus()
  if bus == nil then
    return
  end
  local data = {iccid = "",
                networkOperator = ""}
  local slot_id = get_slot_id()
  if not slot_id then
    return
  end
  if slot_id == SLOT_1 then
    data.card = "SIM1"
  else
    data.card = "SIM2"
  end
  local timer = {}
  timer.cardinality = DELAY_5S
  timer.frequency = RETRY_3_TIMER
  data.iccid = get_sim_iccid_timer(timer)
  data.networkOperator = get_sim_carrier_timer(timer)
  if NEW_SIM_STATUS and NEW_SIM_STATUS == SIM_ERR then
    data.connection = false
  else
    data.connection = true
  end
  local msg = {data = data,
               type = "modem/card_connection"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
M.events.modem.card_traffic_statistics = {enable = true,
                                          set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_traffic_statistics.enable = value.enable
  end
  return 0
end,
                                          get_events_data = function()
  local bus = M.get_modem_bus()
  if bus == nil then
    return
  end
  local iccid = {}
  iccid.bus = bus
  local traffic_data = utils.call_rpc("modem", "get_traffic_config", iccid)
  if not traffic_data or (type(traffic_data) ~= "table") then
    return
  end
  local slot_id = get_slot_id()
  if not slot_id then
    return
  end
  local timer = {cardinality = DELAY_5S,
                 frequency = RETRY_3_TIMER}
  local iccid = get_sim_iccid_timer(timer)
  local carrier = get_sim_carrier_timer(timer)
  local resp_config = utils.call_rpc("modem", "get_slot_config", {bus = bus})
  if slot_id == SLOT_1 then
    traffic_data.sim1Iccid = iccid
    traffic_data.sim1NetworkOperator = carrier
    if resp_config and type(resp_config.sim2) == "table" then
      traffic_data.sim2Iccid = resp_config.sim2.iccid
      traffic_data.sim2NetworkOperator = resp_config.sim2.carrier
    else
      traffic_data.sim2Iccid = ""
      traffic_data.sim2NetworkOperator = ""
    end
  else
    traffic_data.sim2Iccid = iccid
    traffic_data.sim2NetworkOperator = carrier
    if resp_config and type(resp_config.sim1) == "table" then
      traffic_data.sim1Iccid = resp_config.sim1.iccid
      traffic_data.sim1NetworkOperator = resp_config.sim1.carrier
    else
      traffic_data.sim1Iccid = ""
      traffic_data.sim1NetworkOperator = ""
    end
  end
  local msg = {data = traffic_data,
               type = "modem/card_traffic_statistics"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
M.events.modem.card_lock = {enable = true,
                            set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_lock.enable = value.enable
  end
  return 0
end,
                            get_events_data = function()
  local data = {}
  if LOCK_CARD_INFO.slot_id == SLOT_1 then
    data.card = "SIM1"
  else
    data.card = "SIM2"
  end
  data.lock = LOCK_CARD_INFO.lock_card
  data.traffic_total = LOCK_CARD_INFO.traffic_total
  data.threshold = LOCK_CARD_INFO.threshold
  local timer = {cardinality = DELAY_5S,
                 frequency = RETRY_3_TIMER}
  data.iccid = get_sim_iccid_timer(timer)
  data.networkOperator = get_sim_carrier_timer(timer)
  local msg = {data = data,
               type = "modem/card_lock"}
  log.debug("msg: " .. cjson.encode(msg))
  return msg
end}
local get_sim_conn_event = function()
  repeat
    NEW_SIM_STATUS = get_sim_status()
  until true
  if OLD_SIM_STATUS ~= NEW_SIM_STATUS and OLD_SIM_STATUS == SIM_ERR or NEW_SIM_STATUS == SIM_ERR then
    ubus.call("gl-cloud", "subscribe_events_notify", M.events.modem.card_connection.get_events_data())
    ubus.call("gl-cloud", "notify-sim-status")
    log.debug("OLD_SIM_STATUS:" .. OLD_SIM_STATUS .. " NEW_SIM_STATUS:" .. NEW_SIM_STATUS)
    OLD_SIM_STATUS = NEW_SIM_STATUS
  end
end
local get_slot_switch_event = function()
  local slot
  build_in_model()
  if BUILD_IN_MODEM == 0 then
    return
  end
  local watcher, err = file.inotify()
  if not watcher then
    log.err(err)
    return
  end
  local wd, err = watcher:add(SWITCH_SLOT_EVENT_FILE, file.IN_MODIFY)
  if not wd then
    log.err(err)
    return
  end
  repeat
    local s, err = watcher:wait()
    log.err(err)
  until true
  if slot ~= SLOT_1 then elseif DUPLICATE_SLOT_SWITCH == slot then end
  log.debug("Repeat the slot switch event and ignore it!")
end
local traffic_threshold_exceeded = function(slot_id)
  if (not modem_bus) then
    return nil
  end
  local t4 = {}
  t4.bus = modem_bus
  local resp = utils.call_rpc("modem", "get_traffic_config", t4)
  if not resp or (type(resp) ~= "table") then
    log.debug("get_traffic_config response is invalid!")
    return nil
  end
  if slot_id ~= SLOT_1 and slot_id ~= SLOT_2 then
    log.debug("slot_id is illegal!")
    return nil
  end
  if slot_id == SLOT_1 then
    do
      local sim1_config = resp.sim1_limit
      if not sim1_config then
        log.debug("sim1_limit response does not exist!")
        return nil
      end
      LOCK_CARD_INFO.traffic_total = resp.sim1_traffic_total
      LOCK_CARD_INFO.threshold = resp.sim1_limit.threshold
      if resp.sim1_limit.enable ~= true then
        return false
      end
      if tonumber(resp.sim1_traffic_total) >= tonumber(resp.sim1_limit.threshold) then
        LOCK_CARD_INFO.lock_card = true
        LOCK_CARD_INFO.slot_id = slot_id
        return true
      else
        return false
      end
    end
  end
  do
    local sim2_config = resp.sim2_limit
    if not sim2_config then
      log.debug("sim2_limit response does not exist!")
      return nil
    end
    LOCK_CARD_INFO.traffic_total = resp.sim2_traffic_total
    LOCK_CARD_INFO.threshold = resp.sim2_limit.threshold
    if resp.sim2_limit.enable ~= true then
      return false
    end
    if tonumber(resp.sim2_traffic_total) >= tonumber(resp.sim2_limit.threshold) then
      LOCK_CARD_INFO.lock_card = true
      LOCK_CARD_INFO.slot_id = slot_id
      return true
    else
      return false
    end
  end
  return nil
end
local report_lock_card_event = function()
  repeat
    local lock_flag
    local slot_id = get_slot_id()
    local timer = {}
    timer.cardinality = 0
    timer.frequency = 1
    log.debug("slot_id is illegal!")
  until true
  if file.access(TRAFFIC_SLOT1_RESET_EVENT_FILE) then
    traffic_reset_slot1 = file.readfile(TRAFFIC_SLOT1_RESET_EVENT_FILE, "n")
  end
  if file.access(TRAFFIC_SLOT2_RESET_EVENT_FILE) then
    traffic_reset_slot2 = file.readfile(TRAFFIC_SLOT2_RESET_EVENT_FILE, "n")
  end
  LOCK_CARD_INFO.iccid = get_sim_iccid_timer(timer)
  LOCK_CARD_INFO.networkOperator = get_sim_carrier_timer(timer)
  if (traffic_reset_slot1 == SLOT_1 or traffic_reset_slot1 == SLOT_2) and LOCK_CARD_INFO.lock_card == true and traffic_threshold_exceeded(slot_id) == false and LOCK_CARD_INFO.slot_id == slot_id then
    log.debug("Traffic reset slot 1, report card lock release event!")
    LOCK_CARD_INFO.lock_card = false
    LOCK_CARD_INFO.slot_id = slot_id
    ubus.call("gl-cloud", "subscribe_events_notify", M.events.modem.card_lock.get_events_data())
    ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
    LOCK_REPORT_AGAIN = true
    os.execute("echo 0 > /etc/gl_slot_switch_event/traffic_reset_slot1")
    log.debug("Reset slot1 traffic, clear flags")
    if (traffic_reset_slot2 == SLOT_1 or traffic_reset_slot2 == SLOT_2) and LOCK_CARD_INFO.lock_card == true and traffic_threshold_exceeded(slot_id) == false and LOCK_CARD_INFO.slot_id == slot_id then
      log.debug("Traffic reset slot 2, report card lock release event!")
      LOCK_CARD_INFO.lock_card = false
      LOCK_CARD_INFO.slot_id = slot_id
      ubus.call("gl-cloud", "subscribe_events_notify", M.events.modem.card_lock.get_events_data())
      ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
      LOCK_REPORT_AGAIN = true
      os.execute("echo 0 > /etc/gl_slot_switch_event/traffic_reset_slot2")
      log.debug("Reset slot2 traffic, clear flags")
      lock_flag = traffic_threshold_exceeded(slot_id)
      if (lock_flag ~= true or LOCK_REPORT_AGAIN == true or lock_flag == true) and OLD_SLOT_ID ~= slot_id then
        ubus.call("gl-cloud", "subscribe_events_notify", M.events.modem.card_lock.get_events_data())
        LOCK_REPORT_AGAIN = false
        log.debug("Traffic exceeds quota, report card lock event!")
        if slot_id == SLOT_1 then
          os.execute("echo 1 > /etc/gl_slot_switch_event/traffic_reset_slot1")
        end
        if slot_id == SLOT_2 then
          os.execute("echo 2 > /etc/gl_slot_switch_event/traffic_reset_slot2")
        end
        if sim1_1min_timer_flag == 1 or sim1_5min_timer_flag == 1 then
          sim1_tmr:cancel()
          sim1_1min_timer_flag = 0
          sim1_5min_timer_flag = 0
          sim1_1min_frist_flag = false
          sim1_5min_frist_flag = false
          if sim2_1min_timer_flag == 1 or sim2_5min_timer_flag == 1 then
            sim2_tmr:cancel()
            sim2_1min_timer_flag = 0
            sim2_5min_timer_flag = 0
            sim2_1min_frist_flag = false
            sim2_5min_frist_flag = false
          end
        end
        log.debug("Record lock card ID: " .. LOCK_CARD_INFO.slot_id)
        OLD_SLOT_ID = LOCK_CARD_INFO.slot_id
      end
    end
  end
end
sim1_tmr = time.timer(function()
  ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
  if sim1_1min_timer_flag == 1 then
    log.debug("Exit the sim1 1-minute timing cycle")
    sim1_1min_timer_flag = 0
  end
  if sim1_5min_timer_flag == 1 then
    log.debug("Exit the sim1 5-minute timing cycle")
    sim1_5min_timer_flag = 0
  end
end)
local sim2_tmr = time.timer(function()
  ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
  if sim2_1min_timer_flag == 1 then
    log.debug("Exit the sim2 1-minute timing cycle")
    sim2_1min_timer_flag = 0
  end
  if sim2_5min_timer_flag == 1 then
    log.debug("Exit the sim2 5-minute timing cycle")
    sim2_5min_timer_flag = 0
  end
end)
local report_traffic_event = function()
  repeat
    if (BUILD_IN_MODEM ~= 1) or not slot_id then
    else
      local sim_status = get_sim_status()
      if not sim_status or (sim_status == SIM_ERR) then
        log.debug("The SIM card does not exist and traffic threshold reporting is stopped..")
      else
        local bus = M.get_modem_bus()
      end
      log.err("get bus failed!")
    end
  until true
  if LOCK_CARD_INFO.lock_card == true and LOCK_CARD_INFO.slot_id == slot_id then
    log.debug("The card is currently locked and traffic threshold event reporting is suspended.")
  else
    local t6 = {}
    t6.bus = bus
    local resp = utils.call_rpc("modem", "get_traffic_config", t6)
    if not resp or (type(resp) ~= "table") then
      log.debug("get_traffic_config resp invalid!")
    else
      local sim1_config = resp.sim1_limit
      if (slot_id == SLOT_1) and not sim1_config then
        log.debug("sim1_limit response does not exist!")
      else
        local sim2_config = resp.sim2_limit
        if (slot_id == SLOT_2) and not sim2_config then
          log.debug("sim2_limit response does not exist!")
        else
          local slot_type = get_slot_type()
        end
      end
    end
  end
  if slot_type == DUAL_SLOT then
    if slot_id == SLOT_1 and type(resp.sim1_limit) == "table" and resp.sim1_limit.enable == true then
      local sim1_traffic_total = resp.sim1_traffic_total
      local sim1_traffic_threshold = resp.sim1_limit.threshold
      if tonumber(sim1_traffic_total) >= 0 and tonumber(sim1_traffic_threshold) > 0 then
        do
          local sim1_used_percentage = tonumber(sim1_traffic_total) / tonumber(sim1_traffic_threshold)
          log.debug("SIM1 used: " .. sim1_used_percentage .. "%")
          if sim1_used_percentage then
          end
          if sim1_1min_timer_flag == 0 then
            log.debug("Enter the sim1 1-minute timing cycle")
          end
          sim1_1min_frist_flag = true
          log.debug("SIM1 traffic usage exceeds 90%, report immediately")
          ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
          if sim1_5min_frist_flag == true then
            sim1_5min_frist_flag = false
          end
          sim1_1min_timer_flag = 1
          sim1_tmr:set(DELAY_1MIN)
          if sim2_1min_timer_flag == 1 or sim2_5min_timer_flag == 1 then
            sim2_tmr:cancel()
          end
        end
      else
        if slot_id == SLOT_2 and type(resp.sim2_limit) == "table" and resp.sim2_limit.enable == true then
          local sim2_traffic_total = tonumber(resp.sim2_traffic_total)
          local sim2_traffic_threshold = tonumber(resp.sim2_limit.threshold)
          if sim2_traffic_total >= 0 and sim2_traffic_threshold > 0 then
          end
          do
            local sim2_used_percentage = tonumber(sim2_traffic_total) / tonumber(sim2_traffic_threshold)
            log.debug("SIM2 used: " .. sim2_used_percentage .. "%")
            if sim2_used_percentage then
            end
            if sim2_1min_timer_flag == 0 then
              log.debug("Enter the sim2 1-minute timing cycle")
            end
            sim2_1min_frist_flag = true
            log.debug("SIM2 traffic usage exceeds 90%, report immediately")
            ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
            if sim2_5min_frist_flag == true then
              sim2_5min_frist_flag = false
            end
            sim2_tmr:set(DELAY_1MIN)
            if sim1_1min_timer_flag == 1 or sim1_5min_timer_flag == 1 then
              sim1_tmr:cancel()
              sim2_1min_timer_flag = 1
            end
            log.debug("Enter the sim2 5-minute timing cycle")
            if sim2_5min_frist_flag == false then
              sim2_5min_frist_flag = true
              log.debug("SIM2 traffic usage is lower than 90%, report immediately")
              ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
            end
            sim2_1min_frist_flag = false
            sim2_tmr:set(DELAY_5MIN)
            if sim1_1min_timer_flag == 1 or sim1_5min_timer_flag == 1 then
              sim1_tmr:cancel()
              sim2_5min_timer_flag = 1
            end
          end
          if type(resp.sim1_limit) == "table" and resp.sim1_limit.enable == true then
            local sim1_traffic_total = tonumber(resp.sim1_traffic_total)
            local sim1_traffic_threshold = tonumber(resp.sim1_limit.threshold)
            if sim1_traffic_total >= 0 and sim1_traffic_threshold > 0 then
              do
                local sim1_used_percentage = tonumber(sim1_traffic_total) / tonumber(sim1_traffic_threshold)
                log.debug("SIM1 used: " .. sim1_used_percentage .. "%")
                if sim1_used_percentage then
                end
                if sim1_1min_timer_flag == 0 then
                  log.debug("Enter the sim1 1-minute timing cycle")
                end
                sim1_1min_frist_flag = true
                log.debug("SIM1 traffic usage exceeds 90%, report immediately")
                ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
                if sim1_5min_frist_flag == true then
                  sim1_5min_frist_flag = false
                end
                sim1_tmr:set(DELAY_1MIN)
                sim1_1min_timer_flag = 1
              end
            end
          end
        end
      end
    end
    log.debug("Enter the sim1 5-minute timing cycle")
    if sim1_5min_frist_flag == false then
      sim1_5min_frist_flag = true
      log.debug("SIM1 traffic usage is lower than 90%, report immediately")
      ubus.call("gl-cloud", "notify", M.events.modem.card_traffic_statistics.get_events_data())
    end
    sim1_1min_frist_flag = false
    sim1_5min_timer_flag = 1
    sim1_tmr:set(DELAY_5MIN)
    if sim2_1min_timer_flag == 1 or sim2_5min_timer_flag == 1 then
      sim2_tmr:cancel()
    end
  end
end
M.events.modem.periodic_report = {enable = true,
                                  start_report = function()
  build_in_model()
  if BUILD_IN_MODEM == 1 then
    modem_bus = M.get_modem_bus()
    log.debug("modem_bus: " .. modem_bus)
    eco.run(get_sim_conn_event)
    eco.run(get_slot_switch_event)
    eco.run(report_lock_card_event)
    eco.run(report_traffic_event)
  end
end}
return M

