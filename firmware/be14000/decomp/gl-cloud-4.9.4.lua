-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "glcloud-4.9.4.luac" was compiled with Lua 5.4 --

local cjson = require("cjson")
local file = require("eco.file")
local http = require("eco.http.client")
local log = require("eco.log")
local emqtt = require("eco.mqtt")
local sys = require("eco.sys")
local dns = require("eco.dns")
local time = require("eco.time")
local ubus = require("eco.ubus")
local sync = require("eco.sync")
local sha256 = require("eco.hash.sha256")
local hmac = require("eco.hash.hmac")
local hex = require("eco.encoding.hex")
local uci = require("uci")
local utils = require("cloud.utils")
local iot = require("cloud.iot")
local router = require("cloud.router")
local cloud = require("gl.cloud")
local cellular = require("cloud.cellular")
local MSG_TYPE_PLAIN = 2
local MSG_TYPE_AES = 50
local has_cert = false
local force_reconnect_now, mqtt_connected, reconnect_delay, reconnect_tmr = false, nil, 0
local BIND_CODE = {REQUEST_FAIL = -1,
                   UNBIND = 0,
                   ISBIND = 1}
cjson.encode_empty_table_as_object(false)
sys.signal(sys.SIGINT, function()
  print("\nGot SIGINT, now quit")
  eco.unloop()
end)
sys.signal(sys.SIGTERM, function()
  print("\nGot SIGTERM, now quit")
  eco.unloop()
end)
if eco.VERSION_MAJOR > 3 then
  eco.set_panic_hook(function(traceback1, traceback2)
    log.err(traceback1)
    log.err(traceback2)
  end)
else
  function eco.panic_hook(err)
    log.err(err)
  end
end
local g_device_info = {}
local g_attributes = {}
local g_subscribe_attributes = {}
local g_subscribe_events = {}
local g_commands = {}
local g_events = {}
local g_timing_event_index = {}
local dump_device_info = function()
  log.debug(cjson.encode(g_device_info))
end
local mqtt_publish = function(mqtt, topic, data, qos)
  local mt = MSG_TYPE_PLAIN
  if has_cert then
  end
  local err
  data, err = cloud.encrypt(data)
  if not data then
    log.err("encrypt fail:", err)
    return nil
  end
  mt = MSG_TYPE_AES
  mqtt:publish(topic, table.concat({"GL", string.char(mt), "\000\000\000", data}), qos)
end
local topic_prefix
local loglevel = log.INFO
log.set_ident("gl-cloud")
log.set_level(loglevel)
local get_sign = function(timestamp, Mark)
  local mac, sn, ddns = g_device_info.mac, g_device_info.sn, g_device_info.device_id
  local sn2 = file.readfile("/proc/gl-hw-info/device_sn_bak", "*l")
  if sn2 == "" then
    return nil
  end
  sn2 = hex.encode(sha256.sum(sn2))
  local ctx = hmac.new(sha256, sn)
  ctx:update(mac)
  ctx:update(ddns)
  ctx:update(timestamp)
  ctx:update(sn2)
  ctx:update(Mark)
  return hex.encode(ctx:final())
end
local init_device_info = function()
  local features = router.get_router_support_feature_list()
  local mac = utils.get_alive_msg(features) or {}
  g_device_info = mac
  local mac = utils.get_device_model() or ""
  g_device_info.model = mac
  mac = file.readfile("/proc/gl-hw-info/device_mac", "*l")
  if mac and mac ~= "" then
    mac = mac:gsub(":", "")
    g_device_info.mac = mac
  else
    g_device_info.mac = ""
  end
  local sn = file.readfile("/proc/gl-hw-info/device_sn", "*l")
  if sn and sn ~= "" then
    g_device_info.sn = sn
  else
    g_device_info.sn = ""
  end
  local device_id = file.readfile("/proc/gl-hw-info/device_ddns", "*l")
  if device_id and device_id ~= "" then
    g_device_info.device_id = device_id
  else
    g_device_info.device_id = ""
  end
  local version = file.readfile("/etc/glversion", "*l")
  if version and version ~= "" then
    g_device_info.version = version
  else
    g_device_info.version = ""
  end
  local version_type = file.readfile("/etc/version.type", "*l")
  if version_type and version_type ~= "" then
    g_device_info.version_type = version_type
  else
    g_device_info.version_type = ""
  end
  local version_date = sys.sh("date -u -d \"$(cat /etc/version.date)\" +\"%s\"")
  if version_date and version_date ~= "" then
    version_date = string.gsub(version_date, "\n", "")
    version_date, version_date_utc = tostring(tonumber(version_date) - 57600), tonumber(version_date) - 57600
    do
      if string.len(version_date) ~= 13 then
        version_date = version_date .. "000"
      end
      g_device_info.version_date = version_date
    end
  else
    g_device_info.version_date = ""
  end
  do
    local country_code = utils.get_device_country_code()
    if country_code == "" then
      country_code = file.readfile("/proc/gl-hw-info/country_code", "*l") or ""
      if country_code == "" then
        country_code = "US"
      end
    end
    g_device_info.country_code = country_code
  end
end
local notify_network_info = function(mqtt)
  local notifies = {}
  local t2 = {}
  t2.ipaddr = utils.get_iface_ip("lan") or ""
  notifies["network/lan_info"] = t2
  t2 = {}
  t2.ipaddr = utils.get_iface_ip("guest") or ""
  notifies["network/guest_info"] = t2
  notifies["network/routes"] = {routes = utils.get_routes()}
  for typ, data in pairs(notifies) do
    t11 = {type = typ,
             data = data}
    ubus.call("gl-cloud", "notify", t11)
  end
end
local notify_sim_status = function(mqtt)
  local data = utils.call_rpc("modem", "get_info")
  ubus.call("gl-cloud", "notify", {type = "modem/info", data = data})
end
local notify_cellular_event = function(msg)
  if msg.type == "card_switch" then
    ubus.call("gl-cloud", "subscribe_events_notify", cellular.events.modem.card_switch.get_events_data(msg))
  elseif msg.type == "card_lock" then
    ubus.call("gl-cloud", "subscribe_events_notify", cellular.events.modem.card_lock.get_events_data(msg))
  end
end
local init_device_tsl = function()
  for k, v in pairs(router.get_router_support_features()) do
    if k == "attributes" then
      for m, n in pairs(v) do
        g_attributes[m] = n
      end
    end
    if k == "commands" then
      for m, n in pairs(v) do
        g_commands[m] = n
      end
    end
    if k == "events" then
      for m, n in pairs(v) do
        g_events[m] = n
      end
    end
  end
  for k, v in pairs(iot.get_iot_support_features()) do
    if k == "attributes" then
      for m, n in pairs(v) do
        g_attributes[m] = n
      end
    end
    if k == "commands" then
      for m, n in pairs(v) do
        g_commands[m] = n
      end
    end
    if k == "events" then
      for m, n in pairs(v) do
        g_events[m] = n
      end
    end
  end
  for k, v in pairs(g_attributes) do
    log.debug("feature", k)
    if g_attributes[k] ~= nil then
      for m, n in pairs(g_attributes[k]) do
        log.debug("\t", "attributes", m, n)
      end
    end
    if g_commands[k] ~= nil then
      for m, n in pairs(g_commands[k]) do
        log.debug("\t", "commands", m, n)
      end
    end
    if g_events[k] ~= nil and type(g_events[k]) == "table" then
      for m, n in pairs(g_events[k]) do
        log.debug("\t", "events", m, n, n.enable)
      end
      if g_events[k].periodic_report ~= nil and g_events[k].periodic_report.enable then
        g_timing_event_index[#g_timing_event_index + 1] = k
      end
    end
  end
end
local get_filtering_attributes = function(feature, attributes)
  local value
  if attributes ~= nil then
    value = attributes
  else
    value = g_attributes[feature].get_callback()
  end
  if not value then
    return {[feature] = {}}
  end
  if type(value) == "number" then
    return {[feature] = value}
  end
  if g_subscribe_attributes == nil or g_subscribe_attributes[feature] == nil then
    return value
  end
  local item = {[feature] = {}}
  for k, v in pairs(g_subscribe_attributes[feature]) do
    local t = utils.split(v, ".")
    local attribute = t[3]
    local key = t[4]
    if value[attribute] == nil then
      item[feature][attribute] = {}
    elseif key == nil then
      item[feature][attribute] = value[attribute]
    end
    if key ~= nil then
      if value[attribute] ~= nil then
        item[feature][attribute] = {}
        item[feature][attribute][key] = value[attribute][key]
      end
    else
      log.debug(feature, attribute, key, "not found")
    end
  end
  item.id = utils.get_snowflake_id()
  item.time = utils.get_current_time()
  return item
end
local start_report = function()
  for i = 1, #g_timing_event_index do
    local event_feature = g_timing_event_index[i]
    local report = g_events[event_feature].periodic_report
    if not report.running then
      report.start_report()
      report.running = true
    end
  end
end
init_device_info()
init_device_tsl()
dump_device_info()
local format_time = function(seconds)
  local hours = math.floor(seconds / 3600)
  local minutes = math.floor(seconds % 3600 / 60)
  return string.format("%02d:%02d:%02d", hours, minutes, seconds % 60)
end
local handle_bind_http_response = function(resp, err)
  if not resp then
    return {code = -3, msg = err}
  end
  if resp.code ~= 200 then
    return {code = resp.code, msg = "wrong response"}
  end
  if not resp.body then
    return {code = -4, msg = "no body"}
  end
  resp = cjson.decode(resp.body)
  local code = resp.code
  if code ~= 0 then
    return {code = code, msg = resp.msg}
  end
  return {code = 0}
end
local bind_device = function(devinfo, url, token, id)
  local body = {}
  local sn2 = file.readfile("/proc/gl-hw-info/device_sn_bak", "*l") or ""
  body.ddns = devinfo.device_id
  body.mac = devinfo.mac
  body.sn = devinfo.sn
  body.password = sn2
  body.description = ""
  if string.find(url, "self") then
    body.name = devinfo.device_id
  else
    if string.find(url, "org") then
      body.orgId = id
      body.name = devinfo.device_id or ""
    else
      local opt = devinfo.device_id or ""
      body.name = opt
      body.orderId = ""
      body.storage = ""
      body.varId = id
    end
  end
  opt = {headers = {token = token, ["content-type"] = "application/json", ["Cloud-Request-Source"] = "Router"},
         insecure = true}
  log.debug("<bind_device> login server from:" .. url, "token:" .. token)
  local resp, err = http.post(url, cjson.encode(body), opt)
  return handle_bind_http_response(resp, err)
end
local rebind_device = function(devinfo, url, token)
  url = string.format("%s/cloud-api/cloud/v2/device/reActivate?mac=%s", url, devinfo.mac)
  local opt = {headers = {token = token, ["content-type"] = "application/json", ["Cloud-Request-Source"] = "Router"},
               insecure = true}
  local resp, err = http.post(url, nil, opt)
  return handle_bind_http_response(resp, err)
end
local bindurl_is_valid = function(url)
  local c = uci.cursor()
  local custom_enable = c:get("gl-cloud", "@cloud[0]", "custom_enable") or "0"
  local valid_url = {}
  valid_url.cn = "https://api.gl-inet.cn"
  valid_url.others = "https://api.goodcloud.xyz"
  if custom_enable ~= "0" or url == valid_url.cn or url == valid_url.others then
    return true
  end
  valid_url.cn = valid_url.cn .. "/"
  valid_url.others = valid_url.others .. "/"
  local pattern = "^(https://.-/)"
  local url_match = string.match(url, pattern)
  if not url_match then
    return false
  end
  local ret = false
  if url_match ~= valid_url.cn then
    ret = url_match == valid_url.others and true
  end
  ret = url_match ~= valid_url.others
  return ret
end
local send_notify = function(mqtt, msg, value)
  local feature_name = value[1]
  local event_name = value[2]
  local id = msg.id or utils.get_snowflake_id()
  local current_time = msg.time or utils.get_current_time()
  local notify_topic = "/sys/" .. topic_prefix .. "/event/" .. msg.type
  local notify_data = {id = id,
                       time = current_time,
                       code = 0,
                       [feature_name] = {}}
  notify_data[feature_name][event_name] = {type = msg.type,
                                           data = msg.data}
  mqtt_publish(mqtt, notify_topic, cjson.encode(notify_data))
  return true
end
local send_alive = function(mqtt, devinfo)
  local msg = utils.update_alive_info(devinfo)
  msg.time = utils.get_current_time()
  mqtt_publish(mqtt, "/device/registration/" .. devinfo.mac, cjson.encode(msg))
end
local trace_hook = function(event)
  local info3 = debug.getinfo(3, "Sl")
  if not info3 then
    return
  end
  local info2 = debug.getinfo(2, "nf")
  local src = info3.short_src
  if info3.currentline ~= -1 then
    src = src .. ":" .. info3.currentline
  end
  log.info(event:upper(), info2.name or info2.func, src)
end
local get_server_url = function(src_format)
  local c = uci.cursor()
  local valid_url = {["gslb.gl-inet.cn"] = {api = "https://api.gl-inet.cn", url = "https://cloud.gl-inet.cn"},
                     ["gslb-cn.goodcloud.xyz"] = {api = "https://api.gl-inet.cn", url = "https://cloud.gl-inet.cn"},
                     ["gslb-eu.goodcloud.xyz"] = {api = "https://api.goodcloud.xyz", url = "https://www.goodcloud.xyz"}}
  local server = c:get("gl-cloud", "@cloud[0]", "server")
  local srv_url = ""
  if src_format == 1 then
    srv_url = c:get("gl-cloud", "@cloud[0]", "srv_url") or valid_url[server].url or "" and c:get("gl-cloud", "@cloud[0]", "srv_api") or valid_url[server].api or ""
  end
  return srv_url
end
local clean_token = function(mac)
  local ser_api = get_server_url(0)
  local url = string.format("%s/cloud-api/cloud/v2/sdk/device/cleanToken", ser_api)
  local timestamp = os.time() .. "000"
  local sign = get_sign(timestamp, "_cleanToken")
  if not sign then
    log.err("clean token fail: no sign")
    return
  end
  local body = {mac = mac,
                timestamp = timestamp,
                sign = sign}
  local opt = {headers = {["Content-Type"] = "application/json"},
               timeout = 5}
  local resp, error = http.post(url, cjson.encode(body), opt)
  log.debug("resp: " .. cjson.encode(resp))
  if not resp then
    log.err("clean token fail: " .. error)
    return
  end
  if resp.code ~= 200 then
    log.err("clean token fail with code " .. resp.code)
    return
  end
  log.info("clean token success")
end
local check_bind = function(mac)
  local ser_api = get_server_url(0)
  local url = string.format("%s/cloud-api/cloud/v2/sdk/device/bind/status", ser_api)
  local timestamp = os.time() .. "000"
  local sign = get_sign(timestamp, "_cleanToken")
  if not sign then
    log.err("check bind fail: no sign")
    return
  end
  local body = {mac = mac,
                timestamp = timestamp,
                sign = sign}
  local opt = {headers = {["Content-Type"] = "application/json"},
               timeout = 5}
  local resp, error = http.post(url, cjson.encode(body), opt)
  log.debug("resp: " .. cjson.encode(resp))
  if not resp then
    log.err("check bind fail: " .. error)
    return BIND_CODE.REQUEST_FAIL
  end
  if resp.code ~= 200 then
    log.err("check bind fail with code " .. resp.code)
    return BIND_CODE.REQUEST_FAIL
  end
  if not resp.body then
    log.err("check bind fail: no body")
    return BIND_CODE.REQUEST_FAIL
  end
  local ok, body_data = pcall(cjson.decode, resp.body)
  if not ok then
    log.err("check bind fail: parse error")
    return BIND_CODE.REQUEST_FAIL
  end
  if not body_data.info or not body_data.info.statusCode then
    log.err("check bind fail: no statusCode")
    return BIND_CODE.REQUEST_FAIL
  end
  local bind_status = body_data.info.statusCode
  if bind_status == 0 then
    log.info("unband Goodcloud, will clean token...")
    clean_token(mac)
  end
  if bind_status == 1 then
    log.info("is band Goodcloud")
    return BIND_CODE.ISBIND
  end
  return BIND_CODE.UNBIND
end
local ubus_init = function(mqtt, devinfo)
  local con, err = ubus.connect()
  if not con then
    log.err(err)
    return
  end
  log.info("Ubus services init done.")
  local t7 = {}
  t7.set_log_level = {function(req, msg)
    local level = msg.level
    log.info("set logevel = " .. level)
    log.set_level(level)
    con:reply(req, {err_code = 0})
  end, {level = ubus.INT32}}
  t7.status = {function(req)
    local t4 = {}
    t4.connected = mqtt_connected and format_time(sys.uptime() - mqtt_connected) or 0
    con:reply(req, t4)
  end}
  t7.dump_features = {function(req, msg)
    local features = {}
    for k, v in pairs(g_attributes) do
      if features[k] == nil then
        features[k] = {}
      end
      if g_commands[k] ~= nil then
        for m, n in pairs(g_commands[k]) do
          if features[k].commands == nil then
            features[k].commands = {}
          end
          features[k].commands[#features[k].commands + 1] = m
        end
      end
      if g_events[k] ~= nil and g_events[k] ~= nil and type(g_events[k]) == "table" then
        for m, n in pairs(g_events[k]) do
          if features[k].events == nil then
            features[k].events = {}
          end
          features[k].events[#features[k].events + 1] = {name = m,
                                                               enable = n.enable}
        end
      end
    end
    con:reply(req, {features = features})
  end, {}}
  t7.dump_subscribe_attributes = {function(req, msg)
    con:reply(req, {subscribe_attributes = g_subscribe_attributes})
  end, {}}
  t7.notify = {function(req, msg)
    local typ = msg.type
    local data = msg.data
    local value = typ and utils.split(typ, "/")
    if (type(typ) ~= "string") or not data or (type(data) ~= "table") or not value then
      return ubus.STATUS_INVALID_ARGUMENT
    end
    local notify_cached = 0
    if not mqtt_connected then
      notify_cached = notify_cached + 1
      if notify_cached > 20 then
        con:reply(req, {code = -1, err = "mqtt disconnected"})
        return
      end
    end
    notify_cached = 0
    eco.run(send_notify, mqtt, msg, value)
  end}
  t7.subscribe_events_notify = {function(req, msg)
    local value = msg.type and utils.split(msg.type, "/")
    local data = msg.data
    if (not value or data) and type(data) ~= "table" then
      return ubus.STATUS_INVALID_ARGUMENT
    end
    local feature = value[1]
    local event = value[2]
    for _, subscribed_event in pairs(g_subscribe_events) do
      if subscribed_event == event then
        local notify_cached = 0
      end
      notify_cached = 0
      local topic = "/sys/" .. topic_prefix .. "/event/" .. feature .. "/" .. event
      local subscribe_events_data = {}
      subscribe_events_data.id = msg.id or utils.get_snowflake_id()
      subscribe_events_data.code = 0
      subscribe_events_data.time = msg.time or utils.get_current_time()
      subscribe_events_data[feature] = {[event] = data}
      mqtt_publish(mqtt, topic, cjson.encode(subscribe_events_data), emqtt.QOS1)
    end
  end}
  t7.alive = {function(req)
    eco.run(send_alive, mqtt, devinfo)
    con:reply(req, {code = 0})
  end, {}}
  t7.bind = {function(req, msg)
    if not bindurl_is_valid(msg.url) then
      con:reply(req, {code = -5, err = "url invaild"})
      return
    end
    if not msg.token then
      con:reply(req, {code = -6, err = "no token"})
      return
    end
    local ret = bind_device(devinfo, msg.url, msg.token, msg.id)
    if ret.msg then
      log.err("code:", ret.code, ", err:", ret.msg)
      con:reply(req, {code = ret.code, err = ret.msg})
      return
    end
    t6 = {code = ret.code}
    con:reply(req, t6)
  end, {url = ubus.STRING, token = ubus.STRING, id = ubus.STRING}}
  t7.rebind = {function(req, msg)
    if not bindurl_is_valid(msg.url) then
      con:reply(req, {code = -5, err = "url invaild"})
      return
    end
    if not msg.token then
      con:reply(req, {code = -6, err = "no token"})
      return
    end
    local ret = rebind_device(devinfo, msg.url, msg.token)
    if ret.msg then
      log.err("code:", ret.code, ", err:", ret.msg)
      con:reply(req, {code = ret.code, err = ret.msg})
      return
    end
    t6 = {code = ret.code}
    con:reply(req, t6)
  end, {url = ubus.STRING, token = ubus.STRING}}
  t7.unbind = {function(req)
    if not mqtt_connected then
      con:reply(req, {code = -1, err = "mqtt disconnected"})
      return
    end
    local status_topic = string.format("/sys/%s/event/goodcloud/device_unbind", topic_prefix)
    local resp = g_events.goodcloud.device_unbind.get_event_data()
    mqtt_publish(mqtt, status_topic, cjson.encode(resp))
    con:reply(req, {code = 0})
    force_reconnect_now = true
    mqtt:close()
    if utils.check_sdwan_enable() then
      utils.stop_sdwan()
    end
  end}
  t7.bind_url = {function(req)
    local c = uci.cursor()
    local mac = g_device_info.mac
    if mac and mac ~= "" then
      mac = mac:gsub(":", "")
    else
      con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "no mac"})
      return
    end
    local srv_api = get_server_url(0)
    local bind_url = string.format("%s/cloud-api/cloud/v2/sdk/device/bind/url", srv_api)
    log.debug("fetch url from:", bind_url)
    local token = c:get("gl-cloud", "@cloud[0]", "token") or ""
    if token == "" then
      con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "Connecting, please retry later"})
      return
    elseif token == "invalid" then
      do
        local bind_status = check_bind(devinfo.mac)
        if bind_status == BIND_CODE.UNBIND then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "Connecting, please retry later"})
          return
        end
        local timestamp = os.time() .. "000"
        local rebind_sign = get_sign(timestamp, "_cleanToken")
        local ser_url = get_server_url(1)
        local rebind_url = string.format("%s/#/deviceBind?sign=%s&timestamp=%s&mac=%s", ser_url, rebind_sign, timestamp, mac)
        con:reply(req, {url = rebind_url, err_code = BIND_CODE.ISBIND})
        reconnect_delay = 5
        reconnect_tmr:set(reconnect_delay)
        return
      else
      end
      do
        local timestamp = os.time() .. "000"
        local ctx = sha256.new()
        ctx:update(token)
        ctx:update(timestamp)
        local sign = hex.encode(ctx:final())
        local body = {mac = mac,
                          timestamp = timestamp,
                          sign = sign}
        local opt = {headers = {["Content-Type"] = "application/json"},
                         insecure = true,
                         timeout = 5}
        local resp, error = http.post(bind_url, cjson.encode(body), opt)
        log.debug("resp: " .. cjson.encode(resp))
        if not resp then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = error})
          return
        end
        if resp.code ~= 200 then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = error})
          return
        end
        if not resp.body then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "no body"})
          return
        end
        local ok, body_data = pcall(cjson.decode, resp.body)
        if not ok then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "parse error"})
          return
        end
        if not body_data.info or not body_data.info.url then
          con:reply(req, {url = "", err_code = BIND_CODE.REQUEST_FAIL, err = "no bind url"})
          return
        end
        con:reply(req, {url = body_data.info.url, err_code = BIND_CODE.UNBIND})
      end
    end
  end}
  t7.cellular_event = {function(req, msg)
    eco.run(notify_cellular_event, msg)
  end}
  t7["notify-network-info"] = {function()
    notify_network_info(mqtt)
  end}
  t7["notify-sim-status"] = {function()
    notify_sim_status(mqtt)
  end}
  t7.reconnect = {function()
    if mqtt_connected then
      force_reconnect_now = true
      mqtt:close()
    else
      reconnect_tmr:set(1)
    end
  end}
  t7.trace = {function()
    for _, co in ipairs(eco.all()) do
      debug.sethook(co, trace_hook, "rc")
    end
  end}
  con:add("gl-cloud", t7)
  con:listen("gl-cloud", function(ev, msg)
    local feature = msg.feature
    local events = msg.events
    log.debug("Received msg " .. cjson.encode(msg))
    if g_subscribe_attributes[feature] ~= nil then
      local resp = {topic = "/sys/" .. topic_prefix .. "/event/" .. feature .. "/subscribe_attribute_report"}
      log.debug("Publish msg", cjson.encode(get_filtering_attributes(feature, attributes)))
      mqtt_publish(mqtt, resp.topic, cjson.encode(get_filtering_attributes(feature, attributes)))
    end
    if not events then return end
    for k, v in pairs(events) do
      if g_events[feature] and g_events[feature][k].enable then
        local resp = {topic = "/sys/" .. topic_prefix .. "/event/" .. feature .. "/" .. k,
                          payload = {}}
        resp.payload.id = utils.get_snowflake_id()
        resp.payload.time = utils.get_current_time()
        resp.payload[feature] = g_events[feature][k].get_event_data(v)
        log.debug("Publish msg", cjson.encode(resp.payload))
        mqtt_publish(mqtt, resp.topic, cjson.encode(resp.payload))
      end
    end
  end)
  con:listen("network.interface", function(ev, params)
    local interface = params.interface
    if interface ~= "wan" and interface ~= "wwan" then
      return
    end
    if params.action ~= "ifup" then
      return
    end
    if reconnect_delay > 0 then
      log.info("reconnect mqtt now due to network", interface, "up")
      reconnect_tmr:set(1)
    end
  end)
  con:listen("ntp.valid", function()
    if not mqtt_connected then
      reconnect_tmr:set(1)
    end
  end)
  time.sleep(1000)
end
local fetch_ca = function(server)
  local url = string.format("https://%s/getCaCert/ca.crt", server)
  log.info("fetch ca from:", url)
  local resp, err = http.get(url, {insecure = true})
  if not resp then
    log.err("fetch ca fail: " .. err)
    return false
  end
  if resp.code ~= 200 then
    log.err("fetch ca fail with code " .. resp.code)
    return false
  end
  if not resp.body then
    log.err("fetch ca fail: no body")
    return false
  end
  file.writefile("/var/run/cloud/ca.crt", resp.body)
  return true
end
local fetch_server = function(devinfo)
  local c = uci.cursor()
  local server = c:get("gl-cloud", "@cloud[0]", "server")
  local token = c:get("gl-cloud", "@cloud[0]", "token")
  local keepalive = c:get("gl-cloud", "@cloud[0]", "keepalive")
  if not server then
    log.err("not found cloud server")
    return nil
  end
  if has_cert and not fetch_ca(server) then
    return nil
  end
  local mac, sn, device_id = devinfo.mac, devinfo.sn, devinfo.device_id
  local url
  local device_type = utils.get_device_type(devinfo.model)
  local timestamp = os.time() .. "000"
  local passwd = file.readfile("/proc/gl-hw-info/device_sn_bak", "*l")
  if not passwd then
    log.err("Device passwd is nil.")
    return nil
  end
  passwd = hex.encode(sha256.sum(passwd))
  local ctx = hmac.new(sha256, sn)
  ctx:update(mac)
  ctx:update(device_id)
  ctx:update(timestamp)
  ctx:update(passwd)
  local sign = hex.encode(ctx:final())
  url = string.format("https://%s/v2/device/auth?deviceType=%s&mac=%s&sn=%s&ddns=%s&timestamp=%s&sign=%s&token=%s", server, device_type, mac, sn, device_id, timestamp, sign, token or "")
  log.info("fetch server from:", "https://" .. server .. "/v2/device/auth")
  local resp, err = http.get(url, {insecure = true})
  if not resp then
    log.err("fetch server fail: " .. err)
    return nil
  end
  if resp.code ~= 200 then
    log.err("fetch server fail with code " .. resp.code)
    return nil
  end
  local body = resp.body
  if not body then
    log.err("fetch server fail: no body")
    return nil
  end
  local ok, body_data = pcall(cjson.decode, body)
  if not ok then
    log.err("fetch server fail: parse error")
    return nil
  end
  local code = body_data.code
  if code ~= 0 then
    log.err("fetch server fail:" .. code, body_data.msg)
    if code == -4 then
      do
        local is_bind = check_bind(mac)
        if is_bind == BIND_CODE.ISBIND then
          c:set("gl-cloud", "@cloud[0]", "token", "invalid")
          c:commit("gl-cloud")
          file.sync()
          local config = utils.call_rpc("cloud", "get_config")
          if config then
            t25 = {name = "cloud.status", data = config}
            ubus.call("gl-session", "notify", t25)
          end
        elseif is_bind == BIND_CODE.UNBIND then
          reconnect_tmr:set(1)
        end
      end
    end
    return nil
  end
  do
    local info = body_data.info
    if not info then
      log.err("fetch server fail: no info")
      return nil
    end
    if info.token then
      c:set("gl-cloud", "@cloud[0]", "token", info.token)
      c:commit("gl-cloud")
      file.sync()
    end
    if keepalive then
      info.keepalive = keepalive
      log.info("use keepalive from client config:", keepalive)
    end
    return info
  end
end
local fetch_mqtt_info = function(mqtt, devinfo)
  local server = fetch_server(devinfo)
  if not server then return false end
  local answers, err = dns.query(server.ip)
  if not answers then
    log.err(err)
    return false
  end
  local found_ip = false
  for _, a in ipairs(answers) do
    if a.type == dns.TYPE_A then
      mqtt:set("ipaddr", a.address)
      found_ip = true
      break
    end
  end
  if not found_ip then
    log.err("resolve \"" .. server.ip .. "\" fail: not found")
    return false
  end
  if not has_cert or not server.id then
    local id = server.id or ""
    local port = devinfo.mac or ""
    id = id .. port
  end
  port = has_cert and server.port or server.noTslPort
  log.info("connect mqtt broker:", server.ip, port)
  mqtt:set("port", tonumber(port))
  mqtt:set("keepalive", tonumber(server.keepalive))
  mqtt:set("username", id)
  mqtt:set("password", server.password)
  return true
end
local parse_mqtt_msg = function(data)
  if data:sub(1, 2) ~= "GL" then
    log.err("invalid msg head", data)
    return nil
  end
  local mt = data:byte(3)
  data = data:sub(7)
  if mt == MSG_TYPE_PLAIN then
    return data
  end
  if mt ~= MSG_TYPE_AES then
    return nil
  end
  local err
  data, err = cloud.decrypt(data)
  if not data then
    log.err("decrypt fail: " .. err)
    return nil
  end
end
local handle_request = function(mqtt, msg, payload)
  local id = payload.id
  local current_time = utils.get_current_time()
  local resp = {}
  local err_list = {}
  resp.payload = {}
  local t = utils.split(msg.topic, "/")
  if t[1] == "sys" and t[5] == "attribute" and t[6] == "get_request" then
    local featurekey = payload.feature_keys
    if featurekey and type(featurekey) == "table" then
      do
        for _, key in ipairs(featurekey) do
          local value = g_attributes[key]
          if value then
            resp.payload[key] = value.get_callback()
          end
          if not resp.payload[key] and (key ~= "") then
            err_list[#err_list + 1] = key
          end
        end
        if #err_list > 0 then
          resp.payload.err_list = err_list
        end
      else
        for k, v in pairs(g_attributes) do
          resp.payload[k] = v.get_callback()
        end
      end
      resp.payload.id = id
      resp.payload.time = current_time
      resp.payload.code = 0
      resp.topic = string.gsub(msg.topic, "get_request", "get_respond")
      mqtt_publish(mqtt, resp.topic, cjson.encode(resp.payload))
    end
  else
    if t[1] == "sys" and t[5] == "attribute" and t[6] == "set_request" then
      do
        local data = payload
        resp.topic = string.gsub(msg.topic, "set_request", "set_respond")
        resp.payload.id = id
        resp.payload.err_list = {}
        resp.payload.code = 0
        for k, v in pairs(data) do
          if k ~= "id" and g_attributes[k] ~= nil and g_attributes[k].set_callback ~= nil then
            local res = g_attributes[k].set_callback(v)
            local err_code = 0
            local err_msg = "unknown error"
            if type(res) == "table" then
              err_code = tonumber(res.code or res.err_code) or 0
            else
              if type(res) == "number" then
                if not tonumber(res) then err_code = 0 end
              end
            end
            if err_code ~= 0 then
              resp.payload.code = err_code
              resp.payload.err_list[#resp.payload.err_list + 1] = {module = k,
                                                                               msg = err_msg}
            end
          end
        end
        resp.payload.time = current_time
        mqtt_publish(mqtt, resp.topic, cjson.encode(resp.payload))
      end
    else
      if t[1] == "sys" and t[5] == "command" then
        do
          local module = t[6]
          local method = t[7]
          local resp_payload = {}
          if method == "set_subscribe_attribute" then
            if #payload[module][method].subscribe_attribute_list == 0 then
              g_subscribe_attributes[module] = nil
              log.debug("clear", module, "subscribe attributes")
            else
              ubus.send("gl-cloud", {feature = module})
              g_subscribe_attributes[module] = payload[module][method].subscribe_attribute_list
              log.debug(cjson.encode(g_subscribe_attributes))
            end
          elseif g_commands[module] ~= nil then
            if g_commands[module][method] ~= nil then
              resp_payload = g_commands[module][method](payload)
            end
          else
            log.err("command", module, method, "no found")
          end
          resp.topic = string.gsub(msg.topic, "request", "respond")
          resp.payload.id = id
          resp.payload.time = current_time
          resp.payload.code = 0
          resp.payload[module] = {}
          resp.payload[module][method] = {}
          if resp_payload and type(resp_payload) == "table" then
            if resp_payload.code and resp_payload.code ~= 0 then
              resp.payload.code = resp_payload.code
              resp.payload.msg = resp_payload.msg or "unknown error"
            else
              resp.payload[module][method] = resp_payload
            end
          end
          mqtt_publish(mqtt, resp.topic, cjson.encode(resp.payload))
        end
      else
        if t[1] == "sys" then
          if t[5] == "event" then
            do
              local data = payload
              local method = t[6]
              if method == "subscribe_request" then
                for k, v in pairs(data) do
                  if k ~= "id" then
                    for m, n in pairs(v) do
                      if n.enable == true then
                        if m == "uplink_type_switch" then
                          utils.send_link_change()
                        end
                        if not utils.table_contains(g_subscribe_events, m) then
                          g_subscribe_events[#g_subscribe_events + 1] = m
                        end
                      else
                        for p, q in pairs(g_subscribe_events) do
                          if m == q then
                            table.remove(g_subscribe_events, p)
                          end
                        end
                      end
                    end
                  end
                end
              else
                for k, v in pairs(data) do
                  if k ~= "id" then
                    for m, n in pairs(v) do
                      g_events[k][m].set_event_config(n)
                    end
                  end
                end
              end
              resp.topic = string.gsub(msg.topic, "request", "respond")
              resp.payload.id = id
              resp.payload.time = current_time
              resp.payload.code = 0
              mqtt_publish(mqtt, resp.topic, cjson.encode(resp.payload))
            end
          end
        end
      end
    end
  end
end
local mqtt_init = function(devinfo)
  local opts = {id = devinfo.mac,
                clean_session = true}
  if has_cert then
    opts.ssl = true
    opts.ca = "/var/run/cloud/ca.crt"
    opts.cert = "/proc/gl-hw-info/device_cert"
    opts.key = "/proc/gl-hw-info/device_key"
  end
  local mqtt = emqtt.new(opts)
  topic_prefix = devinfo.model .. "/" .. devinfo.version .. "/" .. devinfo.mac
  log.debug(topic_prefix)
  mqtt:on({conack = function(ack)
    log.info("conack:", ack.rc, ack.reason)
    if ack.rc ~= 0 then
      return
    end
    mqtt_connected = sys.uptime()
    reconnect_delay = 0
    mqtt:subscribe("/sys/" .. topic_prefix .. "/attribute/get_request")
    mqtt:subscribe("/sys/" .. topic_prefix .. "/attribute/set_request")
    mqtt:subscribe("/sys/" .. topic_prefix .. "/event/subscribe_request")
    for k, v in pairs(g_commands) do
      for m, n in pairs(v) do
        mqtt:subscribe("/sys/" .. topic_prefix .. "/command/" .. k .. "/" .. m .. "/request")
      end
      mqtt:subscribe("/sys/" .. topic_prefix .. "/command/" .. k .. "/" .. "set_subscribe_attribute" .. "/request")
    end
    mqtt:subscribe("/sys/" .. topic_prefix .. "/event/subscribe_request")
    local msg = devinfo
    msg.time = utils.get_current_time()
    msg = utils.update_alive_info(msg)
    mqtt_publish(mqtt, "/device/registration/" .. devinfo.mac, cjson.encode(msg))
    start_report()
  end, publish = function(msg)
    local payload = parse_mqtt_msg(msg.payload)
    if not payload then
      log.err("invalid msg from:", msg.topic)
      return
    end
    local masked_payload = payload
    local valid = string.find(payload, "email") and masked_payload:gsub("\"email\":\".-\"", "\"email\":\"*********\"")
    log.debug("payload:", masked_payload)
    local valid, err_msg = pcall(cjson.decode, payload)
    if not valid then
      log.err("payload:", payload, ",", err_msg)
      return
    end
    payload = cjson.decode(payload)
    eco.run(handle_request, mqtt, msg, payload)
  end, error = function(err)
    log.err("mqtt:", err)
  end})
  return mqtt
end
local parse_config = function()
  local c = uci.cursor()
  local log_level = c:get("gl-cloud", "@cloud[0]", "log") or "INFO"
  if type(log[log_level]) ~= "number" then
    log.err("invalid log level:", log_level)
  else
    log.set_level(log[log_level])
  end
end
local main = function()
  local c = uci.cursor()
  if arg[1] == "-trace" then
    debug.sethook(trace_hook, "rc")
  end
  log.set_flags(log.FLAG_LF | log.FLAG_FILE)
  log.set_ident("gl-cloud")
  log.info("lua-eco version:", eco.VERSION)
  local mqtt = mqtt_init(g_device_info)
  parse_config()
  eco.run(ubus_init, mqtt, g_device_info)
  local cond = sync.cond()
  reconnect_tmr = time.timer(function()
    cond:signal()
  end)
  repeat
    mqtt:run()
    mqtt_connected = nil
    force_reconnect_now = false
    reconnect_delay = 5
    reconnect_delay = reconnect_delay * 2
    local token_invalid = ""
  until true
  if reconnect_delay > 30 then
    reconnect_delay = 30
  end
end
main()

