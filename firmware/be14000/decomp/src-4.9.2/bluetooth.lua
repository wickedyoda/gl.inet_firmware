-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "bluetooth.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local M = {attributes = {},
           commands = {},
           events = {}}
M.attributes.bluetooth = {get_callback = function()
  local config = {}
  local basic_ble_scan = {}
  local get_scan_config = utils.call_rpc("b2r", "get_scan_config")
  if (not get_scan_config) then
    return ERROR_CODE_RPC_ERROR
  end
  basic_ble_scan.enabled = get_scan_config.scan_enable
  basic_ble_scan.scan_type = get_scan_config.scan_type
  basic_ble_scan.scan_interval = tonumber(get_scan_config.scan_interval)
  basic_ble_scan.scan_window = tonumber(get_scan_config.scan_window)
  basic_ble_scan.scan_phy = tonumber(get_scan_config.scan_phy)
  config.basic_ble_scan = basic_ble_scan
  local legacy_ble_scan = {}
  local get_legacy_scan_config = utils.call_rpc("b2r", "get_legacy_scan_config")
  if (not get_legacy_scan_config) then
    return ERROR_CODE_RPC_ERROR
  end
  legacy_ble_scan.enabled = get_legacy_scan_config.legacy_scan_enable
  legacy_ble_scan.rssi = tonumber(get_legacy_scan_config.rssi)
  legacy_ble_scan.mac_filter_enabled = get_legacy_scan_config.mac_filter_enable
  legacy_ble_scan.mac_filter = get_legacy_scan_config.mac_list
  legacy_ble_scan.raw_data_filter_enabled = get_legacy_scan_config.data_filter_enable
  legacy_ble_scan.raw_data_filter = get_legacy_scan_config.data_list
  config.legacy_ble_scan = legacy_ble_scan
  local extended_ble_scan = {}
  local get_extended_scan_config = utils.call_rpc("b2r", "get_extended_scan_config")
  if (not get_extended_scan_config) then
    return ERROR_CODE_RPC_ERROR
  end
  extended_ble_scan.enabled = get_extended_scan_config.extended_scan_enable
  extended_ble_scan.rssi = tonumber(get_extended_scan_config.rssi)
  extended_ble_scan.mac_filter_enabled = get_extended_scan_config.mac_filter_enable
  extended_ble_scan.mac_filter = get_extended_scan_config.mac_list
  extended_ble_scan.raw_data_filter_enabled = get_extended_scan_config.data_filter_enable
  extended_ble_scan.raw_data_filter = get_extended_scan_config.data_list
  config.extended_ble_scan = extended_ble_scan
  local periodic_ble_scan = {}
  local get_sync_scan_config = utils.call_rpc("b2r", "get_sync_scan_config")
  if (not get_sync_scan_config) then
    return ERROR_CODE_RPC_ERROR
  end
  periodic_ble_scan.enabled = get_sync_scan_config.sync_scan_enable
  periodic_ble_scan.skip = tonumber(get_sync_scan_config.skip)
  periodic_ble_scan.timeout = tonumber(get_sync_scan_config.timeout)
  periodic_ble_scan.sync_list = {}
  for _, item in ipairs(get_sync_scan_config.sync_list) do
    local temp = {sync_mac = item.address,
                    sync_mac_type = item.address_type,
                    sid = item.sid}
    table.insert(periodic_ble_scan.sync_list, temp)
  end
  config.periodic_ble_scan = periodic_ble_scan
  local remote_service = {}
  local get_remote_config = utils.call_rpc("b2r", "get_remote_config")
  if (not get_remote_config) then
    return ERROR_CODE_RPC_ERROR
  end
  remote_service.enabled = get_remote_config.remote_status
  remote_service.remote_type = get_remote_config.remote_type
  do
    local mqtt_cfg = {host = get_remote_config.mqtt_cfg.host,
                        port = get_remote_config.mqtt_cfg.port,
                        tls_enabled = get_remote_config.mqtt_cfg.tls_status,
                        encryption_mode = get_remote_config.mqtt_cfg.encryption_mode,
                        ca_cert = get_remote_config.mqtt_cfg.ca_cert}
    if mqtt_cfg.encryption_mode == 1 then
      mqtt_cfg.client_cert = get_remote_config.mqtt_cfg.client_cert
      mqtt_cfg.client_key = get_remote_config.mqtt_cfg.private_key
      mqtt_cfg.client_key_password = get_remote_config.mqtt_cfg.key_password
    end
    mqtt_cfg.username = get_remote_config.mqtt_cfg.username
    mqtt_cfg.password = get_remote_config.mqtt_cfg.password
    mqtt_cfg.client_id = get_remote_config.mqtt_cfg.client_id
    mqtt_cfg.qos = get_remote_config.mqtt_cfg.qos
    mqtt_cfg.alive_interval = get_remote_config.mqtt_cfg.alive_interval
    mqtt_cfg.cmd_topic = get_remote_config.mqtt_cfg.cmd_topic
    mqtt_cfg.resp_topic = get_remote_config.mqtt_cfg.resp_topic
    mqtt_cfg.report_topic = get_remote_config.mqtt_cfg.report_topic
    remote_service.mqtt_cfg = mqtt_cfg
    remote_service.http_cfg = {report_url = get_remote_config.http_cfg.report_url,
                                 auth_type = get_remote_config.http_cfg.auth_type,
                                 username = get_remote_config.http_cfg.basic_username,
                                 password = get_remote_config.http_cfg.basic_password}
    config.remote_service = remote_service
  end
  do
    local report_cfg = utils.call_rpc("b2r", "get_scan_repo_config")
    if (not report_cfg) then
      return ERROR_CODE_RPC_ERROR
    end
    report_cfg.err_code = nil
    config.report_cfg = report_cfg
    return config
  end
end,
                          set_callback = function(values)
  if values.basic_ble_scan ~= nil then
    do
      local basic_ble_scan = {scan_enable = value.enabled}
      if basic_ble_scan.scan_enable then
        basic_ble_scan.scan_type = value.scan_type
        basic_ble_scan.scan_interval = value.scan_interval
        basic_ble_scan.scan_window = value.scan_window
        basic_ble_scan.scan_phy = value.scan_phy
      end
      utils.call_rpc("b2r", "set_scan_config", basic_ble_scan)
    end
  end
  if values.legacy_ble_scan ~= nil then
    do
      local legacy_ble_scan = {legacy_scan_enable = value.enabled}
      if legacy_ble_scan.legacy_scan_enable then
        legacy_ble_scan.rssi = value.rssi
        legacy_ble_scan.mac_filter_enable = value.mac_filter_enabled
        if legacy_ble_scan.mac_filter_enable then
          legacy_ble_scan.mac_list = value.mac_filter
        end
        legacy_ble_scan.data_filter_enable = value.raw_data_filter_enabled
        if legacy_ble_scan.data_filter_enable then
          for _, obj in ipairs(value.raw_data_filter) do
            for key, value in pairs(obj) do
              if type(value) == "number" then
                if value < 10 then
                  obj[key] = string.format("%02d", value)
                else
                  obj[key] = tostring(value)
                end
              end
            end
          end
          legacy_ble_scan.data_list = value.raw_data_filter
        end
      end
      utils.call_rpc("b2r", "set_legacy_scan_config", legacy_ble_scan)
    end
  end
  if values.extended_ble_scan ~= nil then
    do
      local extended_ble_scan = {extended_scan_enable = value.enabled}
      if extended_ble_scan.extended_scan_enable then
        extended_ble_scan.rssi = value.rssi
        extended_ble_scan.mac_filter_enable = value.mac_filter_enabled
        if extended_ble_scan.mac_filter_enable then
          extended_ble_scan.mac_list = value.mac_filter
        end
        extended_ble_scan.data_filter_enable = value.raw_data_filter_enabled
        if extended_ble_scan.data_filter_enable then
          for _, obj in ipairs(value.raw_data_filter) do
            for key, value in pairs(obj) do
              if type(value) == "number" then
                if value < 10 then
                  obj[key] = string.format("%02d", value)
                else
                  obj[key] = tostring(value)
                end
              end
            end
          end
          extended_ble_scan.data_list = value.raw_data_filter
        end
      end
      utils.call_rpc("b2r", "set_extended_scan_config", extended_ble_scan)
    end
  end
  if values.periodic_ble_scan ~= nil then
    do
      local periodic_ble_scan = {sync_scan_enable = value.enabled}
      if periodic_ble_scan.sync_scan_enable then
        periodic_ble_scan.skip = value.skip
        periodic_ble_scan.timeout = value.timeout
        periodic_ble_scan.sync_list = {}
        for _, item in ipairs(value.sync_list) do
          local temp = {address = item.sync_mac,
                                address_type = item.sync_mac_type,
                                sid = item.sid}
          table.insert(periodic_ble_scan.sync_list, temp)
        end
      end
      utils.call_rpc("b2r", "set_sync_scan_config", periodic_ble_scan)
    end
  end
  if values.remote_service ~= nil then
    do
      local remote_service = {remote_status = value.enabled}
      if remote_service.remote_status then
        remote_service.remote_type = value.remote_type
        if remote_service.remote_type == 0 then
          remote_service.mqtt_cfg = {}
          remote_service.mqtt_cfg.host = value.mqtt_cfg.host
          remote_service.mqtt_cfg.port = value.mqtt_cfg.port
          remote_service.mqtt_cfg.tls_status = value.mqtt_cfg.tls_enabled
          if remote_service.mqtt_cfg.tls_status then
            remote_service.mqtt_cfg.encryption_mode = value.mqtt_cfg.encryption_mode
            remote_service.mqtt_cfg.ca_cert = value.mqtt_cfg.ca_cert
            if remote_service.mqtt_cfg.encryption_mode == 1 then
              remote_service.mqtt_cfg.client_cert = value.mqtt_cfg.client_cert
              remote_service.mqtt_cfg.private_key = value.mqtt_cfg.client_key
              remote_service.mqtt_cfg.key_password = value.mqtt_cfg.client_key_password
            end
          end
          remote_service.mqtt_cfg.username = value.mqtt_cfg.username
          remote_service.mqtt_cfg.password = value.mqtt_cfg.password
          remote_service.mqtt_cfg.client_id = value.mqtt_cfg.client_id
          remote_service.mqtt_cfg.qos = value.mqtt_cfg.qos
          remote_service.mqtt_cfg.alive_interval = value.mqtt_cfg.alive_interval
          remote_service.mqtt_cfg.cmd_topic = value.mqtt_cfg.cmd_topic
          remote_service.mqtt_cfg.resp_topic = value.mqtt_cfg.resp_topic
          remote_service.mqtt_cfg.report_topic = value.mqtt_cfg.report_topic
        elseif remote_service.remote_type == 1 then
          remote_service.http_cfg = {}
          remote_service.http_cfg.report_url = value.http_cfg.report_url
          remote_service.http_cfg.auth_type = value.http_cfg.auth_type
          if remote_service.http_cfg.auth_type == 1 then
            remote_service.http_cfg.basic_password = value.http_cfg.username
            remote_service.http_cfg.basic_username = value.http_cfg.password
          end
        end
      end
      utils.call_rpc("b2r", "set_remote_config", remote_service)
    end
  end
  if values.report_cfg ~= nil then
    do
      local report_cfg = {repo_interval = value.repo_interval,
                              data_format = get_scan_repo_config.data_format,
                              repo_adv_data = value.repo_adv_data}
      utils.call_rpc("b2r", "set_scan_repo_config", report_cfg)
    end
  end
end}
M.commands.bluetooth = {scan = function(value)
  local result = utils.call_rpc("b2r", "scan", value.bluetooth.scan)
  result.err_code = nil
  return result
end}
M.events.bluetooth = {}
M.events.bluetooth.repo_adv_data = {enable = false,
                                    intervals = 10,
                                    set_event_config = function(value)
  if value.enable ~= nil then
    M.events.bluetooth.repo_adv_data.enable = value.enable
    M.events.bluetooth.repo_adv_data.intervals = value.intervals
    if value.intervals >= 1000 and value.intervals <= 7200000 then
      local repo_config = utils.call_rpc("b2r", "get_scan_repo_config")
      repo_config.repo_interval = math.ceil(value.intervals / 1000)
      utils.call_rpc("b2r", "set_scan_repo_config", repo_config)
    end
  end
  return 0
end,
                                    get_event_data = function(value)
  return value
end}
return M

