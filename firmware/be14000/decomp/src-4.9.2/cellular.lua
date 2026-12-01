-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "cellular.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local file = require("eco.file")
local time = require("eco.time")
local log = require("eco.log")
local cjson = require("cjson")
local sys = require("eco.sys")
local M = {}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local IPV4_ONLY = 0
local IPV6_ONLY = 1
local IPV4_AND_IPV6 = 2
local ONLINE = 0
local OFFLINE = 1
local DUAL_SLOT = 1
local SINGLE_SLOT = 0
local SIM_PUK = 5
local SIM_ERR = 4
local SIM_READY = 3
local SIM_PIN = 2
local IPV4_TYPE = 1
local SLOT_1 = 1
local SLOT_2 = 2
local SIM_SLOT_1 = 1
local SIM_SLOT_2 = 2
local DELAY_5MIN = 300
local DELAY_1MIN = 60
local DELAY_30S = 30
local DELAY_5S = 5
local RETRY_3_TIMER = 3
local PERCENTAGE_90 = 0.9
local OLD_SIM_STATUS, NEW_SIM_STATUS = SIM_ERR
local LOCK_CARD_INFO = {}
local BUILD_IN_MODEM
local sim1_5min_timer_flag = 0
local sim1_1min_timer_flag = 0
local sim2_1min_timer_flag = 0
local sim2_5min_timer_flag = 0
local sim1_1min_frist_flag = false
local sim1_5min_frist_flag = false
local sim2_1min_frist_flag = false
local sim2_5min_frist_flag = false
local modem_bus
local EXTERNAL_ID = 3
M.attributes = {}
M.commands = {}
M.events = {}
function M.get_modem_bus()
  local bus = sys.sh(". /lib/functions/modem.sh && get_modem_bus")
  if bus then
    return string.gsub(bus, "\n", "")
  end
  return nil
end
function M.get_modem_iccid(bus)
  local iccid = sys.sh(". /lib/functions/modem.sh && get_sim_iccid " .. bus)
  if iccid then
    return string.gsub(iccid, "\n", "")
  end
  return nil
end
function M.get_current_sim_slot(bus)
  local cellular_status = utils.call_rpc("modem", "get_cellular_status")
  if not cellular_status or (type(cellular_status.modems) ~= "table") then
    return nil
  end
  local status = cellular_status.modems[1]
  return tonumber(status.current_sim_slot)
end
local get_traffic_threshold = function(current_sim)
  local bus = M.get_modem_bus()
  if not bus then return nil end
  bus = bus:gsub("\n", "")
  local size = {}
  size.KB = 1024
  size.MB = 1048576
  size.GB = 1073741824
  local result_size = {}
  result_size.bus = bus
  local config = utils.call_rpc("modem", "get_traffic_config", result_size)
  if config and config.traffic and config.limit and sim_config then
    local bytes = tonumber(sim_config.threshold)
    if not bytes then
      return ""
    end
  end
  if size[sim_config.unit] then
    local result_size = bytes / size[sim_config.unit]
    result_size = string.format("%d %s", result_size, sim_config.unit)
    return result_size
  end
  return sim_config.threshold or ""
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
  local status_v4, status_v6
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
  local t6 = {}
  t6.sim_config = {}
  modem.slot_config = t6
  modem.sim_card = {}
  t6 = {}
  t6.ip = ""
  t6.dns = {}
  t6.gateway = ""
  t6.netmask = ""
  modem.ipv6 = t6
  local t6 = {}
  t6.ip = ""
  t6.dns = ""
  t6.gateway = ""
  t6.netmask = {}
  modem.ipv4 = t6
  modem.online = OFFLINE
  modem.exist_sim_card = false
  cellular_status = utils.call_rpc("modem", "get_cellular_status")
  if not cellular_status or not cellular_status.modems or (type(cellular_status.modems[1]) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local status = cellular_status.modems[1]
  local current_sim = tonumber(status.current_sim_slot)
  if current_sim ~= SIM_SLOT_1 and current_sim ~= SIM_SLOT_2 then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  modem.exist_sim_card = true
  local bus = status.bus
  if not bus then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local network_status = utils.call_rpc("modem", "get_network_status")
  if not network_status or not network_status.networks or (type(network_status.networks[current_sim]) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local modem_online = network_status.networks[current_sim].status or 0
  modem.status = modem_online
  modem_online = utils.call_rpc("kmwan", "get_config")
  local modem_online_status = utils.call_rpc("kmwan", "get_status")
  local modem_up = ubus.call("network.interface.modem_" .. bus, "status") or {}
  modem_up = modem_up.up or false
  local modem6_up = ubus.call("network.interface.modem_" .. bus .. "_6", "status") or {}
  modem6_up = modem6_up.up or false
  if not modem_online or not modem_online_status then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if modem_online_status.interfaces then
    for _, online in ipairs(modem_online_status.interfaces) do
      if online.interface == "modem_" .. bus then
        status_v4 = online.status_v4
        status_v6 = online.status_v6
      end
    end
  end
  if modem_online.interfaces then
    for _, mode in ipairs(modem_online.interfaces) do
      if mode.interface == "modem_" .. bus then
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
  local sim_info = utils.call_rpc("modem", "get_sim_info")
  if not sim_info or not sim_info.sims or (type(sim_info.sims[current_sim]) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local iccid = ""
  if sim_info then
    iccid = sim_info.sims[current_sim].iccid
    modem.sim_card = sim_info.sims[current_sim]
    modem.sim_card.phone_number = modem.sim_card.number
    modem.sim_card.number = ""
  end
  local sim_status = utils.call_rpc("modem", "get_sim_status")
  if not sim_status or not sim_status.sims or (type(sim_status.sims[current_sim]) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  if sim_status and type(sim_status.sims[current_sim]) == "table" then
    modem.sim_card.status = sim_status.sims[current_sim].status or 0
    modem.sim_card.carrier = sim_status.sims[current_sim].carrier or ""
    modem.sim_card.pin_counter = sim_status.sims[current_sim].pin_counter or 0
  end
  local network_info = utils.call_rpc("modem", "get_network_info")
  if not network_info or not network_info.networks or (type(network_info.networks[current_sim]) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  local sim_network = network_info.networks[current_sim]
  if type(sim_network.ipv4) == "table" then
    modem.ipv4 = sim_network.ipv4
  end
  if type(sim_network.ipv6) == "table" then
    modem.ipv6 = sim_network.ipv6
  end
  if type(sim_network.cell_info) == "table" then
    modem.sim_card.signal = sim_network.cell_info
  end
  modem.slot_config = {}
  modem.slot_config.current_sim = current_sim
  local t23 = {}
  t23.bus = bus
  local slot_failover_config = utils.call_rpc("modem", "get_slot_failover_config", t23)
  if not slot_failover_config or (type(slot_failover_config) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  modem.slot_config.enable_switch = slot_failover_config.enable_switch
  modem.slot_config.enable_timing = slot_failover_config.enable_timing
  if type(slot_failover_config.hour) == "string" and type(slot_failover_config.min) == "string" then
    modem.slot_config.switch_time = slot_failover_config.hour .. ":" .. slot_failover_config.min
  else
    modem.slot_config.switch_time = "03:00"
  end
  modem.slot_config.main_sim = current_sim
  modem.slot_config.sim_config = {}
  t24 = {bus = bus, iccid = iccid, slot = current_sim}
  local sim_config = utils.call_rpc("modem", "get_sim_config", t24)
  if sim_config then
    do
      local current_sim_config = sim_config
      if not current_sim_config.ip_type then
        current_sim_config.ip_type = IPV4_TYPE
      end
      if not current_sim_config.auth then
        current_sim_config.auth = "NONE"
      end
      current_sim_config.threshold = get_traffic_threshold(current_sim)
      modem.slot_config.sim_config = current_sim_config
    end
  else
    modem.slot_config.sim_config = default_sim_config
  end
  modem.external_modules = false
  local cellular_info = utils.call_rpc("modem", "get_cellular_info")
  if not cellular_info or (type(cellular_info.modems) ~= "table") then
    do
      return CLOUD_ERR_RPC_CALL_FAIL
    end
    local modem_version = ""
    local modem_imei = ""
    for _, mod in ipairs(cellular_info.modems) do
      if mod.type == 1 then
        modem.external_modules = true
        modem_version = mod.version or ""
        if not mod.imei then
          break
        end
        if type(mod.imei) ~= "table" then
          break
        end
        for _, v in ipairs(mod.imei) do
          if not v.imei then modem_imei = "" end
        end
      end
    end
    modem.external = {}
    if sim_status then
      if type(sim_status.sims[EXTERNAL_ID]) == "table" then
        modem.external = sim_status.sims[EXTERNAL_ID]
      end
    end
    modem.external.modem_version = modem_version
    modem.external.imei = modem_imei
    if network_status then
      if type(network_status.networks[EXTERNAL_ID]) == "table" then
        modem.external.status = network_status.networks[EXTERNAL_ID].status or 0
      end
    end
    if sim_info then
      if type(sim_info.sims[EXTERNAL_ID]) == "table" then
        modem.external.phone_number = sim_info.sims[EXTERNAL_ID].number or ""
      end
    end
    if network_info then
      if type(network_info.networks[EXTERNAL_ID]) == "table" then
        local external_network = network_info.networks[EXTERNAL_ID]
        if type(external_network.ipv4) == "table" then
          modem.external.ipv4_ip = external_network.ipv4.ip or ""
        end
        if type(external_network.ipv6) == "table" then
          modem.external.ipv6 = external_network.ipv6
        end
        if type(external_network.cell_info) == "table" then
          modem.external.signal = external_network.cell_info
        end
      end
    end
    modem.external.sim_config = {}
    local external_config = utils.call_rpc("modem", "get_sim_config", {bus = modem.external.bus, iccid = modem.external.iccid, slot = 1})
    if external_config then
      local current_external_config = external_config
      if not current_external_config.ip_type then
        current_external_config.ip_type = IPV4_TYPE
      end
      if not current_external_config.auth then
        current_external_config.auth = "NONE"
      end
      modem.external.sim_config = current_external_config
    else
      modem.external.sim_config = default_sim_config
    end
    modem.iccids = utils.get_iccids_info()
    return modem
  end
end,
                      set_callback = function(values)
  if not values and (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local network_is_router = utils.network_mode_is_router()
  local network_is_ippt = utils.network_mode_is_ippt()
  if network_is_router ~= true and network_is_ippt ~= true then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "network mode is not router or ippt"}
  end
  local bus = M.get_modem_bus()
  if bus == nil then
    ubus.send("gl-cloud", {feature = "modem"})
    return 0
  end
  local iccid = M.get_modem_iccid(bus)
  local cur_sim_slot = M.get_current_sim_slot()
  local slot_config = values.slot_config
  if type(slot_config) == "table" then
    do
      local config_data = {enable_switch = slot_config.enable_switch,
                               enable_timing = slot_config.enable_timing,
                               current_sim = slot_config.main_sim}
      local minute = values.slot_config.switch_time
      if type(values.slot_config.switch_time) == "string" then
        local hour, minute = values.slot_config.switch_time:match("^(%d?%d):(%d%d)$")
        if hour and minute then
          local i_hour = tonumber(hour)
          local i_minute = tonumber(minute)
          if i_hour >= 0 and i_hour <= 23 and i_minute >= 0 and i_minute <= 59 then
            config_data.hour = hour
            config_data.min = minute
          end
        end
      end
      local t11 = {}
      t11.bus = bus
      local cur_failover_config = utils.call_rpc("modem", "get_slot_failover_config", t11)
      M.compareAndUpdate(cur_failover_config, config_data)
      cur_failover_config.bus = bus
      local reslut = utils.set_rpc("modem", "set_slot_failover_config", cur_failover_config)
      if reslut and reslut.err_code ~= 0 then
        return {code = reslut.err_code, msg = reslut.err_msg}
      end
      if type(slot_config.sim_config) == "table" then
        local sim_config = slot_config.sim_config
        local t14 = {}
        t14.bus = bus
        t14.iccid = iccid
        t14.slot = cur_sim_slot
        local cur_sim_config = utils.call_rpc("modem", "get_sim_config", t14)
        M.compareAndUpdate(cur_sim_config, sim_config)
        cur_sim_config.bus = bus
        cur_sim_config.iccid = iccid
        cur_sim_config.slot = cur_sim_slot
        local resp = utils.set_rpc("modem", "set_sim_config", cur_sim_config)
        if resp and resp.err_code ~= 0 then
          return {code = resp.err_code, msg = resp.err_msg}
        end
      end
    end
    if values.external and type(values.external.sim_config) == "table" then
      local external_sim_config = values.external.sim_config
      local sim_info = utils.call_rpc("modem", "get_sim_info")
      if not sim_info or not sim_info.sims or not sim_info.sims[EXTERNAL_ID] then
      end
      do
        return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "external sim not found"}
      end
    end
    local external_bus = sim_info.sims[EXTERNAL_ID].bus or ""
    local external_iccid = sim_info.sims[EXTERNAL_ID].iccid or ""
    t14 = {}
    t14.bus = external_bus
    t14.iccid = external_iccid
    t14.slot = 1
    local cur_external_sim_config = utils.call_rpc("modem", "get_sim_config", t14)
    M.compareAndUpdate(cur_external_sim_config, external_sim_config)
    cur_external_sim_config.bus = external_bus
    cur_external_sim_config.iccid = external_iccid
    cur_external_sim_config.slot = 1
    local resp = utils.call_rpc("modem", "set_sim_config", cur_external_sim_config)
    if resp and resp.err_code ~= 0 then
      return {code = resp.err_code, msg = resp.err_msg}
    end
  end
end}
M.commands.modem = {get_band_info = function() end,
                    set_connect = function(value)
  local params = {bus = M.get_modem_bus()}
  local resp = utils.call_rpc("modem", "set_connect", params)
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                    disconnect = function(value)
  local params = {bus = M.get_modem_bus()}
  local resp = utils.call_rpc("modem", "disconnec", params)
  if resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end,
                    get_signals = function(value)
  local params = {bus = M.get_modem_bus(),
                  time = value.get_signals.time}
  local resp = utils.call_rpc("modem", "get_signals", params)
  if resp then
    return resp
  elseif resp == nil then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
end}
local get_slot_type = function()
  local model = utils.get_device_model() or ""
  local dual_slots = {x3000 = true,
                      xe3000 = true,
                      x2000 = true,
                      e5800 = true}
  if model == "" then
    return nil
  end
  if dual_slots[model] then
    return DUAL_SLOT
  else
    return SINGLE_SLOT
  end
end
local get_sim_iccid = function()
  if modem_bus == nil then
    modem_bus = M.get_modem_bus()
    return nil
  end
  local result = sys.sh({"gl_modem", "-B", modem_bus, "AT", "AT+ICCID"})
  if not result then
    return nil
  end
  local iccid = string.match(result, "%+ICCID:%s*(%d+)")
  if iccid and iccid ~= "" then
    return iccid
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
  local result = sys.sh({"gl_modem", "-B", modem_bus, "AT", "AT+COPS?"})
  if not result then
    return nil
  end
  local sim_carrier = string.match(result, "%+COPS:%s*%d+,%d+,\"([^\"]+)\"")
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
  local slot_id = M.get_current_sim_slot()
  if not slot_id then
    return nil
  end
  local data = sys.sh({"gl_modem", "-B", modem_bus, "-U", slot_id, "AT", "AT+CPIN?"})
  if not data then
    return nil
  end
  local cpin_prefix = string.match(data, "%+CPIN:%s*(%w+)")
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
M.events.modem.batch_signal = {enable = true,
                               set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_switch.enable = value.enable
  end
  return 0
end,
                               get_events_data = function(params)
  local config = {bus = M.get_modem_bus(),
                  time = 300}
  local data = utils.call_rpc("modem", "get_signals", config)
  if not data then
    return nil
  end
  local msg = {data = data,
               type = "modem/batch_signal"}
  log.debug("card_switch msg: " .. cjson.encode(msg))
  return msg
end}
M.events.modem.card_switch = {enable = true,
                              set_events_config = function(value)
  if value.enable ~= nil then
    M.events.modem.card_switch.enable = value.enable
  end
  return 0
end,
                              get_events_data = function(params)
  local data = {}
  local target = params.target
  if not target then
    return nil
  end
  if target == SLOT_1 then
    data.source = "SIM2"
  else
    data.source = "SIM1"
  end
  if target == SLOT_1 then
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
  log.debug("card_switch msg: " .. cjson.encode(msg))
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
  local slot_id = M.get_current_sim_slot()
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
  local slot_id = M.get_current_sim_slot()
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
                            get_events_data = function(params)
  local data = {}
  local target = params.target
  local lock = params.lock
  if not target or not lock then
    return nil
  end
  if target == SLOT_1 then
    data.card = "SIM1"
  else
    data.card = "SIM2"
  end
  data.lock = lock
  local t7 = {}
  t7.bus = modem_bus
  local resp = utils.call_rpc("modem", "get_traffic_config", t7)
  if not resp or (type(resp) ~= "table") then
    log.debug("get_traffic_config response is invalid!")
    return nil
  end
  if target == SLOT_1 then
    data.traffic_total = resp.traffic[SLOT_1].traffic_total
    data.threshold = resp.limit[SLOT_1].threshold
  else
    data.traffic_total = resp.traffic[SLOT_2].traffic_total
    data.threshold = resp.limit[SLOT_2].threshold
  end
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
    local data = utils.call_rpc("modem", "get_cellular_info")
    if data then
      t4 = {type = "modem/info",
                data = data}
      ubus.call("gl-cloud", "notify", t4)
    end
    log.debug("OLD_SIM_STATUS:" .. OLD_SIM_STATUS .. " NEW_SIM_STATUS:" .. NEW_SIM_STATUS)
    OLD_SIM_STATUS = NEW_SIM_STATUS
  end
end
local sim1_tmr = time.timer(function()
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
local signal_timer = time.timer(function(tmr)
  ubus.call("gl-cloud", "notify", M.events.modem.batch_signal.get_events_data())
  tmr:set(300)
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
    if not resp or (type(resp) ~= "table") or not resp.traffic or not resp.limit then
      log.debug("get_traffic_config resp invalid!")
    else
      local sim1_config = resp.limit[SLOT_1]
      if (slot_id == SLOT_1) and not sim1_config then
        log.debug("sim1_limit response does not exist!")
      else
        local sim2_config = resp.limit[SLOT_2]
        if (slot_id == SLOT_2) and not sim2_config then
          log.debug("sim2_limit response does not exist!")
        else
          local slot_type = get_slot_type()
        end
      end
    end
  end
  if slot_type == DUAL_SLOT then
  end
  if type(resp.limit[SLOT_1]) == "table" and resp.limit[SLOT_1].enable == true then
    local sim1_traffic_total = tonumber(resp.traffic[SLOT_1].traffic_total)
    local sim1_traffic_threshold = tonumber(resp.limit[SLOT_1].threshold)
    if sim1_traffic_total >= 0 and sim1_traffic_threshold > 0 then
      do
        local sim1_used_percentage = sim1_traffic_total / sim1_traffic_threshold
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
    end
  end
  if type(resp.limit[SLOT_2]) == "table" and resp.limit[SLOT_2].enable == true then
    local sim2_traffic_total = tonumber(resp.traffic[SLOT_2].traffic_total)
    local sim2_traffic_threshold = tonumber(resp.limit[SLOT_2].threshold)
    if sim2_traffic_total >= 0 and sim2_traffic_threshold > 0 then
      do
        local sim2_used_percentage = sim2_traffic_total / sim2_traffic_threshold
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
      if type(resp.limit[SLOT_1]) == "table" and resp.limit[SLOT_1].enable == true then
        local sim1_traffic_total = tonumber(resp.traffic[SLOT_1])
        local sim1_traffic_threshold = tonumber(resp.limit[SLOT_1].threshold)
        if sim1_traffic_total >= 0 and sim1_traffic_threshold > 0 then
          do
            local sim1_used_percentage = sim1_traffic_total / sim1_traffic_threshold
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
M.events.modem.periodic_report = {enable = true,
                                  start_report = function()
  build_in_model()
  if BUILD_IN_MODEM == 1 then
    modem_bus = M.get_modem_bus()
    log.debug("modem_bus: " .. modem_bus)
    eco.run(get_sim_conn_event)
    eco.run(report_traffic_event)
    signal_timer:set()
  end
end}
return M

