-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "mcu.luac" was compiled with Lua 5.4 --

local ubus = require("eco.ubus")
local utils = require("cloud.utils")
local log = require("eco.log")
local M = {attributes = {},
           commands = {},
           events = {}}
M.attributes.mcu = {get_callback = function()
  local mcu_support = utils.device_has_mcu()
  if (not mcu_support) then
    return nil
  end
  local res = {}
  local mcu = ubus.call("mcu", "status")
  local t6 = {}
  t6.charge_info = "1"
  local mcu_charge = ubus.call("mcu", "cmd_json", t6)
  if mcu and type(mcu) == "table" then
    res.temperature = tonumber(mcu.temperature)
    res.charge_percent = tonumber(mcu.charge_percent)
    res.charging_status = tonumber(mcu.charging_status)
    res.charge_cnt = tonumber(mcu.charge_cnt)
    res.abnormal = mcu.abnormal
    res.abnormal_type = tonumber(mcu.abnormal_type)
    res.fastcharge = mcu.fastcharge
  end
  if type(mcu_charge) == "table" and mcu_charge.voltage then
    res.voltage = string.format("%.3f", mcu_charge.voltage / 1000)
  end
  return res
end,
                    set_callback = function(values)
  return nil
end}
return M

