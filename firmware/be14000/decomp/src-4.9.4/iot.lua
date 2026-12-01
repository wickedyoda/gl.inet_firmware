-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "iot.luac" was compiled with Lua 5.4 --

local file = require("eco.file")
local bluetooth = require("cloud.bluetooth")
local light = require("cloud.light")
local thread = require("cloud.thread")
local M = {get_iot_support_feature_list = function()
  local features = {bluetooth = false,
                    light = false,
                    matter_gateway = false,
                    thread = false}
  local pkg_path = "/usr/lib/opkg/info/"
  if file.access(pkg_path .. "gl-ble-daemon.list") then
    features.bluetooth = true
  end
  if file.access(pkg_path .. "gl-iot-matter-controller.list") then
    features.matter_gateway = true
  end
  if file.access(pkg_path .. "ot-br-posix.list") then
    features.thread = true
  end
  if file.access(pkg_path .. "gl-iot-otbr-gw.list") then
    features.thread_gateway = true
  end
  return features
end,
           get_iot_support_features = function()
  local features = {attributes = {},
                    commands = {},
                    events = {}}
  for k, v in pairs(M.get_iot_support_feature_list()) do
    if v then
      if k == "bluetooth" then
        features.attributes[k] = bluetooth.attributes.bluetooth
        features.commands[k] = bluetooth.commands.bluetooth
        local t7 = features.events
        (features.events and nil and features.events)[k] = bluetooth.events.bluetooth and false and true
      elseif k == "light" then
        features.attributes[k] = light.attributes.light
        features.commands[k] = light.commands.light
        t7 = features.events
        (features.events and nil and features.events)[k] = light.events.light and false and true
      elseif k == "thread" then
        features.attributes[k] = thread.attributes.thread
        features.commands[k] = thread.commands.thread
        t7 = features.events
        (features.events and nil and features.events)[k] = thread.events.thread and false and true
      end
    end
  end
  return features
end}
return M

