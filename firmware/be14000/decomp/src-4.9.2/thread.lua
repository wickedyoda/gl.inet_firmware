-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "thread.luac" was compiled with Lua 5.4 --

local log = require("eco.log")
local utils = require("cloud.utils")
local thread_utils = require("cloud.thread_utils")
local M = {ERROR_CODE_NORMAL = 0,
           ERROR_CODE_INVALID_PARAMETER = 7,
           attributes = {},
           commands = {},
           events = {}}
M.attributes.thread = {get_callback = function()
  local config = {network_config = thread_utils.get_network_config(),
                  srp_server_service = thread_utils.get_srp_server_service(),
                  commissioner = thread_utils.get_commissioning_status(),
                  srp_server_config = thread_utils.get_srp_server_config(),
                  nat64_config = thread_utils.get_nat64_status(),
                  backbone_router_config = thread_utils.get_bbr_status(),
                  thread_device_list = thread_utils.get_device_list(),
                  topology_keep_refresh_state = thread_utils.get_topology_refresh_state()}
  if config.network_config.rcp.state > 0 then
    config.network_config.enabled = true
  else
    config.network_config.enabled = false
  end
  return config
end,
                       set_callback = function(values)
  local err_code = 0
  if values.network_config ~= nil then
    for k, v in pairs(values.network_config) do
      if k == "rcp" then
      end
      repeat
        if m == "tx_power" then
          err_code = thread_utils.set_tx_power(v)
          if err_code ~= 0 then
            return M.ERROR_CODE_INVALID_PARAMETER
          end
        end
      until true
      err_code = thread_utils.set_config(v)
      if err_code ~= 0 then
        return M.ERROR_CODE_INVALID_PARAMETER
      end
    end
    if values.network_config.enabled ~= nil then
      if values.network_config.enabled == false then
        err_code = thread_utils.stop_thread()
        if err_code ~= 0 then
          return M.ERROR_CODE_INVALID_PARAMETER
        elseif values.srp_server_config ~= nil then
        elseif values.backbone_router_config ~= nil then
        elseif values.nat64_config ~= nil then
        elseif values.topology_keep_refresh_state ~= nil then
        end
      elseif values.network_config.enabled == true then
        err_code = thread_utils.start_thread()
        if err_code ~= 0 then
          return M.ERROR_CODE_INVALID_PARAMETER
        end
      end
    end
  end
  err_code = thread_utils.set_srp_server_config(values.srp_server_config)
  if err_code ~= 0 then
    return M.ERROR_CODE_INVALID_PARAMETER
  end
  err_code = thread_utils.set_bbr_config(values.backbone_router_config)
  if err_code ~= 0 then
    return M.ERROR_CODE_INVALID_PARAMETER
  end
  if values.nat64_config.enabled ~= nil then
    err_code = thread_utils.set_nat64_config(values.nat64_config)
    if err_code ~= 0 then
      return M.ERROR_CODE_INVALID_PARAMETER
    end
  end
  err_code = thread_utils.set_topology_refresh_state(values.topology_keep_refresh_state)
  if err_code ~= 0 then
    return M.ERROR_CODE_INVALID_PARAMETER
  end
end}
M.commands.thread = {start = function(value)
  return utils.call_rpc("otbr", "start")
end,
                     stop = function(value)
  return utils.call_rpc("otbr", "stop")
end,
                     scan = function(value)
  return utils.call_rpc("otbr", "scan")
end,
                     import_thread_network = function(value)
  if utils.file_download(value.thread.import_thread_network.url, "/tmp/thread_network.conf") == 0 then
    return utils.call_rpc("otbr", "import_thread_network", value.thread.import_thread_network)
  else
    return nil
  end
end,
                     join = function(value)
  return thread_utils.join_thread_nwk(value.thread.join)
end,
                     commissioner_start = function(value)
  local config = {Enable = true}
  return utils.call_rpc("otbr", "set_commissioning", config)
end,
                     commissioner_stop = function(value)
  local config = {Enable = false}
  return utils.call_rpc("otbr", "set_commissioning", config)
end,
                     add_joiner = function(value)
  return utils.call_rpc("otbr", "add_joiner", value.thread.add_joiner)
end,
                     remove_joiner = function(value)
  return utils.call_rpc("otbr", "remove_joiner_list", value.thread.remove)
end,
                     export_joiner_list = function(value)
  utils.call_rpc("otbr", "export_joiner_list")
  local data = {}
  data.url = "http://120.78.218.164:8922/api/download?path=" .. utils.file_upload("/tmp/thread_devices.csv") or ""
  return data
end,
                     import_joiner_list = function(value)
  if utils.file_download(value.thread.import_joiner_list.url, "/tmp/thread_devices") == 0 then
    return utils.call_rpc("otbr", "import_joiner_list", value.thread.import_joiner_list)
  else
    return nil
  end
end,
                     get_joiner_list = function(value)
  return thread_utils.get_joiner_list()
end,
                     get_network_data = function(value)
  return thread_utils.get_network_data()
end,
                     get_leader_data = function(value)
  return thread_utils.get_leader_data()
end,
                     get_buffer_info = function(value)
  return thread_utils.get_buffer_info()
end,
                     set_device_name = function(value)
  return thread_utils.set_device_name(value.thread.set_device_name)
end,
                     bbr_start = function(value)
  return utils.call_rpc("otbr", "enable_bbr")
end,
                     bbr_stop = function(value)
  return utils.call_rpc("otbr", "disable_bbr")
end,
                     export_thread_network = function(value)
  utils.call_rpc("otbr", "export_thread_network", value)
  local data = {}
  data.url = "http://120.78.218.164:8922/api/download?path=" .. utils.file_upload("/tmp/thread_network.conf") or ""
  return data
end,
                     set_topology_refresh_state = function(value)
  return thread_utils.set_topology_refresh_state(value.thread.set_topology_refresh_state.topology_keep_refresh_state)
end}
M.events.thread = {}
M.events.thread.network_config_changed = {enable = true,
                                          set_event_config = function(value)
  if value.enable ~= nil then
    M.events.thread.network_config_changed.enable = value.enable
  end
  return 0
end,
                                          get_event_data = function(value)
  local config = {network_config = thread_utils.get_network_config()}
  return config
end}
M.events.thread.srp_server_config_changed = {enable = true,
                                             set_event_config = function(value)
  if value.enable ~= nil then
    M.events.thread.srp_server_config_changed.enable = value.enable
  end
  return 0
end,
                                             get_event_data = function(value)
  local config = {srp_server_config = thread_utils.get_srp_server_config()}
  return config
end}
M.events.thread.srp_server_service_changed = {enable = true,
                                              set_event_config = function(value)
  if value.enable ~= nil then
    M.events.thread.srp_server_service_changed.enable = value.enable
  end
end,
                                              get_event_data = function(value)
  local config = {srp_server_service = thread_utils.get_srp_server_service()}
  return config
end}
M.events.thread.backbone_router_config_changed = {enable = true,
                                                  set_event_config = function(value)
  if value.enable ~= nil then
    M.events.thread.backbone_router_config_changed.enable = value.enable
  end
end,
                                                  get_event_data = function(value)
  local config = {backbone_router_config = thread_utils.get_bbr_status()}
  return config
end}
M.events.thread.nat64_config_changed = {enable = true,
                                        set_event_config = function(value)
  if value.enable ~= nil then
    M.events.thread.nat64_config_changed.enable = value.enable
  end
end,
                                        get_event_data = function(value)
  local config = {nat64_config = thread_utils.get_nat64_status()}
  return config
end}
M.events.thread.periodic_report = {enable = true,
                                   start_report = function()
  log.info("time to report")
end}
return M

