-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "wifi.luac" was compiled with Lua 5.4 --

local uci = require("uci")
local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {attributes = {},
           commands = {},
           events = {}}
local CLOUD_ERR_RPC_CALL_FAIL = 20010001
local CLOUD_ERR_INVALID_PARAMETER = 20010002
local MLO_BAND_7G = "7"
local MLO_BAND_8G = "8"
local MLO_BAND_11G = "11"
local MLO_BAND_13G = "13"
local device_model = utils.get_device_model()
local MLO_BAND = {[MLO_BAND_7G] = {"2g", "5g"},
                  [MLO_BAND_8G] = {"2g", "6g"},
                  [MLO_BAND_11G] = {"5g", "6g"},
                  [MLO_BAND_13G] = {"2g", "5g", "6g"}}
local wifi2g_name, wifi5g_name, wifi6g_name, guest6g_name, guest2g_name, guest5g_name, wifi2g_htmode, wifi2g_hwmode, wifi5g_htmode, wifi5g_hwmode, wifi6g_htmode, wifi6g_hwmode, iot2g_name, iot5g_name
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
M.attributes.wifi = {get_callback = function()
  local network_is_router = utils.network_mode_is_router()
  local config = {}
  local resp = utils.call_rpc("wifi", "get_config")
  if not resp or (type(resp.res) ~= "table") then
    return CLOUD_ERR_RPC_CALL_FAIL
  end
  for _, device in ipairs(resp.res) do
    for _, iface in ipairs(device.ifaces) do
      if device.band == "2G" and iface.guest == false and not iface.iot or iface.iot == false then
        wifi2g_name = iface.name
        iface.name = "wifi2g"
      end
      if device.band == "5G" and iface.guest == false and not iface.iot or iface.iot == false then
        wifi5g_name = iface.name
        iface.name = "wifi5g"
      end
      if device.band == "6G" and iface.guest == false then
        wifi6g_name = iface.name
        iface.name = "wifi6g"
      end
      if device.band == "2G" and iface.guest == true then
        guest2g_name = iface.name
        iface.name = "guest2g"
      end
      if device.band == "5G" and iface.guest == true then
        guest5g_name = iface.name
        iface.name = "guest5g"
      end
      if device.band == "6G" and iface.guest == true then
        guest6g_name = iface.name
        iface.name = "guest6g"
      end
      if device.band == "2G" and iface.iot == true then
        iot2g_name = iface.name
        iface.name = "iot2g"
      end
      if device.band == "5G" and iface.iot == true then
        iot5g_name = iface.name
        iface.name = "iot5g"
      end
      if iface.name == "wifi2g" or iface.name == "wifi5g" or iface.name == "wifi6g" then
        iface.hwmode = device.hwmode
        iface.htmode = device.htmode
        iface.txpower = device.txpower
        iface.channel = device.channel
        if iface.name == "wifi2g" then
          wifi2g_hwmode = device.hwmode
          wifi2g_htmode = device.htmode
        end
        if iface.name == "wifi5g" then
          wifi5g_hwmode = device.hwmode
          wifi5g_htmode = device.htmode
        end
        if iface.name == "wifi6g" then
          wifi6g_hwmode = device.hwmode
          wifi6g_htmode = device.htmode
        end
      end
      if iface.name == "wifi6g" then
        iface.psc = not not device.chan_6g_only_psc
      end
      local ifname = iface.name
      iface.ifname = ifname
      iface.device = device.device
      iface.band = device.band
      if type(iface.hidden) == "boolean" then
        iface.hidden = not iface.hidden
      else
        iface.hidden = false
      end
      iface.is_guest_iface = iface.guest
      iface.is_iot_iface = iface.iot
      if network_is_router == false then
        if iface.name == "wifi2g" or iface.name == "wifi5g" or iface.name == "wifi6g" then
          config[ifname] = iface
        end
      else
        config[ifname] = iface
      end
    end
  end
  if device_model == "e5800" then
    config.wifi_main = resp.bandmode
    for _, device in ipairs(resp.res) do
      if device.band == "6G" or device.band == "5G" then
        for _, iface in ipairs(device.ifaces) do
          if iface.guest == true or iface.iot == true then
          else
            if device.band == "5G" then
              iface.name = "wifi5g"
            end
            if device.band == "6G" then
              iface.name = "wifi6g"
            end
            if iface.name == "wifi5g" or iface.name == "wifi6g" then
              iface.hwmode = device.hwmode
              iface.htmode = device.htmode
              iface.txpower = device.txpower
              iface.channel = device.channel
              if iface.name == "wifi5g" then
                wifi5g_hwmode = device.hwmode
                wifi5g_htmode = device.htmode
              end
              if iface.name == "wifi6g" then
                wifi6g_hwmode = device.hwmode
                wifi6g_htmode = device.htmode
              end
            end
            if iface.name == "wifi6g" then
              iface.psc = not not device.chan_6g_only_psc
            end
            local ifname = iface.name
            iface.ifname = ifname
            iface.device = device.device
            iface.band = device.band
            iface.is_guest_iface = iface.guest
            iface.is_iot_iface = iface.iot
            if network_is_router == false then
              if iface.name == "wifi5g" or iface.name == "wifi6g" then
                config.wifi_main[ifname] = iface
              end
            else
              config.wifi_main[ifname] = iface
            end
          end
        end
      end
    end
    config.wifi_guest = {}
    for _, device in ipairs(resp.res) do
      if device.band == "6G" or device.band == "5G" then
        for _, iface in ipairs(device.ifaces) do
          if iface.guest ~= true and iface.iot ~= true then
          else
            if device.band == "5G" then
              iface.name = "guest5g"
            end
            if device.band == "6G" then
              iface.name = "guest6g"
            end
            local ifname = iface.name
            iface.ifname = ifname
            iface.device = device.device
            iface.band = device.band
            iface.is_guest_iface = iface.guest
            if network_is_router == false then
              if iface.name == "wifi5g" or iface.name == "wifi6g" then
                config.wifi_guest[ifname] = iface
              end
            else
              config.wifi_guest[ifname] = iface
            end
          end
        end
      end
    end
  end
  local mlo_resp = utils.call_rpc("wifi", "get_mlo_config")
  if not mlo_resp or (type(mlo_resp.res) ~= "table") then
    return config
  end
  for _, iface in ipairs(mlo_resp.res.ifaces) do
    local ifname = iface.name
    if ifname == "mld0" then
      ifname = "mlo_wifi"
    end
    if ifname == "mld1" then
      if iface.guest == true then
        ifname = "mlo_wifi_guest"
      end
    end
    iface.ifname = ifname
    iface.enabled = iface.mlo_enable
    iface.random_bssid = mlo_resp.res.random_bssid
    iface.is_guest_iface = iface.guest
    if type(iface.mlo_band) == "table" then
      local band = 0
      for _, value in ipairs(iface.mlo_band) do
        band = band + tonumber(string.match(value, "%d+"))
      end
      iface.mlo_band = band
    else
      iface.mlo_band = tonumber(MLO_BAND_7G)
    end
    if type(iface.hidden) == "boolean" then
      iface.hidden = not iface.hidden
    else
      iface.hidden = false
    end
    if network_is_router == false then
      if ifname == "mlo_wifi" then
        config[ifname] = iface
      end
    else
      config[ifname] = iface
    end
  end
  return config
end,
                     set_callback = function(values)
  if not values or (type(values) ~= "table") then
    return {code = CLOUD_ERR_INVALID_PARAMETER, msg = "invalid parameter"}
  end
  local network_is_router = utils.network_mode_is_router()
  if network_is_router == false then
    values.guest5g = nil
    values.guest2g = nil
    values.mlo_wifi_guest = nil
    values.guest6g = nil
    values.iot2g = nil
    values.iot5g = nil
  end
  local c = uci.cursor()
  M.attributes.wifi.get_callback()
  if values.wifi5g then
    do
      local value = values.wifi5g
      value.ifname = wifi5g_name
      value.device = c:get("wireless", wifi5g_name, "device")
      if value.txpower then
        local txpower = {}
        txpower.txpower = value.txpower
        txpower.device = value.device
        local resp_tx = utils.set_rpc("wifi", "set_txpower", txpower)
        if resp_tx and resp_tx.err_code and resp_tx.err_code ~= 0 then
          return {code = resp_tx.err_code, msg = resp_tx.err_msg}
        end
      end
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if value.hwmode and not value.htmode then
        value.htmode = wifi5g_htmode
      end
      if not value.hwmode and value.htmode then
        value.hwmode = wifi5g_hwmode
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      local resp_con = utils.set_rpc("wifi", "set_config", value)
      if resp_con and resp_con.err_code and resp_con.err_code ~= 0 then
        return {code = resp_con.err_code, msg = resp_con.err_msg}
      end
    end
  end
  if values.wifi2g then
    do
      local value = values.wifi2g
      value.init = true
      value.ifname = wifi2g_name
      value.device = c:get("wireless", wifi2g_name, "device")
      if value.txpower then
        local txpower = {}
        txpower.txpower = value.txpower
        txpower.device = value.device
        local resp_tx = utils.set_rpc("wifi", "set_txpower", txpower)
        if resp_tx and resp_tx.err_code and resp_tx.err_code ~= 0 then
          return {code = resp_tx.err_code, msg = resp_tx.err_msg}
        end
      end
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if value.hwmode and not value.htmode then
        value.htmode = wifi2g_htmode
      end
      if not value.hwmode and value.htmode then
        value.hwmode = wifi2g_hwmode
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      local resp_con = utils.set_rpc("wifi", "set_config", value)
      if resp_con and resp_con.err_code and resp_con.err_code ~= 0 then
        return {code = resp_con.err_code, msg = resp_con.err_msg}
      end
    end
  end
  if values.guest5g then
    do
      local value = values.guest5g
      value.ifname = guest5g_name
      value.device = c:get("wireless", guest5g_name, "device")
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if value.init == false then
        value.enabled = false
      end
      local resp = utils.set_rpc("wifi", "set_config", value)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.guest2g then
    do
      local value = values.guest2g
      value.ifname = guest2g_name
      value.device = c:get("wireless", guest2g_name, "device")
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if value.init == false then
        value.enabled = false
      end
      local resp = utils.set_rpc("wifi", "set_config", value)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.iot5g then
    do
      local value = values.iot5g
      value.ifname = iot5g_name
      value.device = c:get("wireless", iot5g_name, "device")
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if value.init == false then
        value.enabled = false
      end
      local resp = utils.set_rpc("wifi", "set_config", value)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.iot2g then
    do
      local value = values.iot2g
      value.ifname = iot2g_name
      value.device = c:get("wireless", iot2g_name, "device")
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if value.init == false then
        value.enabled = false
      end
      local resp = utils.set_rpc("wifi", "set_config", value)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if values.wifi6g then
    do
      local value = values.wifi6g
      value.ifname = wifi6g_name
      value.device = c:get("wireless", wifi6g_name, "device")
      if value.txpower then
        local txpower = {}
        txpower.txpower = value.txpower
        txpower.device = value.device
        local resp_tx = utils.set_rpc("wifi", "set_txpower", txpower)
        if resp_tx and resp_tx.err_code and resp_tx.err_code ~= 0 then
          return {code = resp_tx.err_code, msg = resp_tx.err_msg}
        end
      end
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if value.hwmode and not value.htmode then
        value.htmode = wifi6g_htmode
      end
      if not value.hwmode and value.htmode then
        value.hwmode = wifi6g_hwmode
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if type(value.psc) == "boolean" then
        value.chan_6g_only_psc = value.psc
      end
      local resp_con = utils.set_rpc("wifi", "set_config", value)
      if resp_con and resp_con.err_code and resp_con.err_code ~= 0 then
        return {code = resp_con.err_code, msg = resp_con.err_msg}
      end
    end
  end
  if values.guest6g then
    do
      local value = values.guest6g
      value.ifname = guest6g_name
      value.device = c:get("wireless", guest6g_name, "device")
      if value.init == false then
        value.enabled = false
      end
      if value.ifname ~= nil then
        value.iface_name = value.ifname
        value.ifname = nil
      end
      if type(value.hidden) == "boolean" then
        value.hidden = not value.hidden
      end
      if value.init == false then
        value.enabled = false
      end
      local resp = utils.set_rpc("wifi", "set_config", value)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
  end
  if device_model == "e5800" then
    if values.wifi_main then
      do
        local usemode = values.wifi_main.usemode
        local useband = c:get("wireless", "autoparam", "useband")
        if not values.wifi_main.wifi6g then
          if usemode ~= "6g" then
            if useband == "6g" then
              if usemode == "auto" then
              end
            end
          end
        end
        local value = {}
        value.ifname = wifi6g_name
        value.usemode = usemode
        value.device = c:get("wireless", wifi6g_name, "device")
        if value.txpower then
          local txpower = {}
          txpower.txpower = value.txpower
          txpower.device = value.device
          local resp_tx = utils.set_rpc("wifi", "set_txpower", txpower)
          if resp_tx and resp_tx.err_code and resp_tx.err_code ~= 0 then
            return {code = resp_tx.err_code, msg = resp_tx.err_msg}
          end
        end
        if value.ifname ~= nil then
          value.iface_name = value.ifname
          value.ifname = nil
        end
        if value.hwmode and not value.htmode then
          value.htmode = wifi6g_htmode
        end
        if not value.hwmode and value.htmode then
          value.hwmode = wifi6g_hwmode
        end
        if type(value.hidden) == "boolean" then
          value.hidden = not value.hidden
        end
        if type(value.psc) == "boolean" then
          value.chan_6g_only_psc = value.psc
        end
        local resp_con = utils.set_rpc("wifi", "set_config", value)
        if resp_con and resp_con.err_code and resp_con.err_code ~= 0 then
          return {code = resp_con.err_code, msg = resp_con.err_msg}
        end
        if not values.wifi_main.wifi5g then
          if usemode ~= "5g" then
            if useband == "5g" then
              if usemode == "auto" then
              end
            end
          end
        end
        local value = {}
        value.ifname = wifi5g_name
        value.usemode = usemode
        value.device = c:get("wireless", wifi5g_name, "device")
        if value.txpower then
          local txpower = {}
          txpower.txpower = value.txpower
          txpower.device = value.device
          local resp_tx = utils.set_rpc("wifi", "set_txpower", txpower)
          if resp_tx and resp_tx.err_code and resp_tx.err_code ~= 0 then
            return {code = resp_tx.err_code, msg = resp_tx.err_msg}
          end
        end
        if value.ifname ~= nil then
          value.iface_name = value.ifname
          value.ifname = nil
        end
        if value.hwmode and not value.htmode then
          value.htmode = wifi5g_htmode
        end
        if not value.hwmode and value.htmode then
          value.hwmode = wifi5g_hwmode
        end
        if type(value.hidden) == "boolean" then
          value.hidden = not value.hidden
        end
        local resp_con = utils.set_rpc("wifi", "set_config", value)
        if resp_con and resp_con.err_code and resp_con.err_code ~= 0 then
          return {code = resp_con.err_code, msg = resp_con.err_msg}
        end
      end
    end
    if values.wifi_guest then
      if values.wifi_guest.guest6g then
        do
          local value = values.wifi_guest.guest6g
          value.ifname = guest6g_name
          value.device = c:get("wireless", guest6g_name, "device")
          if value.ifname ~= nil then
            value.iface_name = value.ifname
            value.ifname = nil
          end
          if type(value.hidden) == "boolean" then
            value.hidden = not value.hidden
          end
          local resp = utils.set_rpc("wifi", "set_config", value)
          if resp and resp.err_code and resp.err_code ~= 0 then
            return {code = resp.err_code, msg = resp.err_msg}
          end
        end
      end
      if values.wifi_guest.guest5g then
        do
          local value = values.wifi_guest.guest5g
          value.ifname = guest5g_name
          value.device = c:get("wireless", guest5g_name, "device")
          if value.ifname ~= nil then
            value.iface_name = value.ifname
            value.ifname = nil
          end
          if type(value.hidden) == "boolean" then
            value.hidden = not value.hidden
          end
          local resp = utils.set_rpc("wifi", "set_config", value)
          if resp and resp.err_code and resp.err_code ~= 0 then
            return {code = resp.err_code, msg = resp.err_msg}
          end
        end
      end
    end
    local cur_mlo = utils.call_rpc("wifi", "get_mlo_config")
    if cur_mlo ~= nil and cur_mlo.res ~= nil then
    end
    do
      local cur_mlo_wifi, cur_mlo_wifi_guest
    end
    for _, iface in ipairs(cur_mlo.res.ifaces) do
      if iface.name == "mld0" then
        cur_mlo_wifi = iface
      end
      if iface.name == "mld1" then
        cur_mlo_wifi_guest = iface
      end
    end
    if values.mlo_wifi ~= nil then
      local mlo_wifi = values.mlo_wifi
      mlo_wifi.name = "mld0"
      mlo_wifi.ifname = nil
      if type(mlo_wifi.enabled) == "boolean" then
        mlo_wifi.mlo_enable = mlo_wifi.enabled
        mlo_wifi.enabled = nil
      end
      if type(mlo_wifi.is_guest_iface) == "boolean" then
        mlo_wifi.guest = mlo_wifi.is_guest_iface
        mlo_wifi.is_guest_iface = nil
      end
      if mlo_wifi.mlo_band then
        if type(mlo_wifi.mlo_band) == "number" then
          mlo_wifi.mlo_band = tostring(mlo_wifi.mlo_band)
        end
        for key, value in pairs(MLO_BAND) do
          if mlo_wifi.mlo_band == key then
            mlo_wifi.mlo_band = value
            cur_mlo_wifi.mlo_band = nil
          end
        end
      end
      if type(mlo_wifi.hidden) == "boolean" then
        mlo_wifi.hidden = not mlo_wifi.hidden
      end
      if mlo_wifi.init == false then
        mlo_wifi.enabled = false
      end
      M.compareAndUpdate(cur_mlo_wifi, mlo_wifi)
      local resp = utils.set_rpc("wifi", "set_mlo_config", cur_mlo_wifi)
      if resp and resp.err_code and resp.err_code ~= 0 then
        return {code = resp.err_code, msg = resp.err_msg}
      end
    end
    if values.mlo_wifi_guest == nil then
      return t4
    end
    local mlo_wifi_guest = values.mlo_wifi_guest
    mlo_wifi_guest.name = "mld1"
    mlo_wifi_guest.ifname = nil
    if type(mlo_wifi_guest.enabled) == "boolean" then
      mlo_wifi_guest.mlo_enable = mlo_wifi_guest.enabled
      mlo_wifi_guest.enabled = nil
    end
    if type(mlo_wifi_guest.is_guest_iface) == "boolean" then
      mlo_wifi_guest.guest = mlo_wifi_guest.is_guest_iface
      mlo_wifi_guest.is_guest_iface = nil
    end
    if mlo_wifi_guest.mlo_band then
      if type(mlo_wifi_guest.mlo_band) == "number" then
        mlo_wifi_guest.mlo_band = tostring(mlo_wifi_guest.mlo_band)
      end
      for key, value in pairs(MLO_BAND) do
        if mlo_wifi_guest.mlo_band == key then
          mlo_wifi_guest.mlo_band = value
          cur_mlo_wifi_guest.mlo_band = nil
        end
      end
    end
    if type(mlo_wifi_guest.hidden) == "boolean" then
      mlo_wifi_guest.hidden = not mlo_wifi_guest.hidden
    end
    M.compareAndUpdate(cur_mlo_wifi_guest, mlo_wifi_guest)
    local resp = utils.set_rpc("wifi", "set_mlo_config", cur_mlo_wifi_guest)
    if resp and resp.err_code and resp.err_code ~= 0 then
      return {code = resp.err_code, msg = resp.err_msg}
    end
    ubus.send("gl-cloud", {feature = "wifi"})
    return {code = 0}
  end
end}
M.commands.wifi = {}
M.events.wifi = {}
return M

