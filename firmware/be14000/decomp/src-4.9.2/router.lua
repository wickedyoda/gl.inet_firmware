-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "router.luac" was compiled with Lua 5.4 --

local file = require("eco.file")
local utils = require("cloud.utils")
local modem = require("cloud.modem")
local repeater = require("cloud.repeater")
local tethering = require("cloud.tethering")
local lan = require("cloud.lan")
local wifi = require("cloud.wifi")
local clients = require("cloud.clients")
local goodcloud = require("cloud.goodcloud")
local brands = require("cloud.brands")
local base = require("cloud.base")
local system = require("cloud.system")
local ota = require("cloud.ota")
local astrowarp = require("cloud.astrowarp")
local ethernet1 = require("cloud.ethernet1")
local ethernet2 = require("cloud.ethernet2")
local port_forward = require("cloud.port_forward")
local security = require("cloud.security")
local mcu = require("cloud.mcu")
local dpi = require("cloud.dpi")
local cellular = require("cloud.cellular")
local wg_server = require("cloud.wg_server")
local ddns = require("cloud.ddns")
local ipv6 = require("cloud.ipv6")
local kmwan = require("cloud.kmwan")
local vlan_subnet = require("cloud.vlan_subnet")
local cable = require("cloud.cable")
local M = {get_router_support_feature_list = function()
  local features = {base = false,
                    ddns = false,
                    lan = false,
                    log = false,
                    tethering = false,
                    macclone = false,
                    modem = false,
                    netmode = false,
                    portal = false,
                    repeater = false,
                    wifi = false,
                    clients = false,
                    goodcloud = false,
                    brands = false,
                    system = false,
                    ota = false,
                    astrowarp = false,
                    ethernet1 = false,
                    ethernet2 = false,
                    port_forward = false,
                    security = false,
                    mcu = false,
                    dpi = false,
                    wg_server = false,
                    ipv6 = false,
                    kmwan = false,
                    cable = false}
  local pkg_path = "/usr/lib/opkg/info/"
  if file.access(pkg_path .. "gl-sdk4-firewall.list") then
    features.port_forward = true
    features.security = true
  end
  if file.access(pkg_path .. "gl-sdk4-modem.list") then
    features.modem = true
  end
  if file.access(pkg_path .. "gl-sdk4-repeater-v2.list") then
    features.repeater = true
  end
  if file.access(pkg_path .. "gl-sdk4-tethering.list") then
    features.tethering = true
  end
  if file.access(pkg_path .. "gl-sdk4-lan.list") then
    features.lan = true
  end
  if file.access(pkg_path .. "gl-sdk4-cable.list") then
    features.ethernet1 = true
    features.cable = true
    if utils.get_secondwan_support() then
      features.ethernet2 = true
    end
  end
  if file.access(pkg_path .. "gl-sdk4-wifi.list") then
    features.wifi = true
  end
  if file.access(pkg_path .. "gl-sdk4-clients.list") then
    features.clients = true
  end
  if file.access(pkg_path .. "gl-sdk4-cloud.list") then
    features.goodcloud = true
  end
  if file.access(pkg_path .. "gl-sdk4-cloud.list") then
    features.brands = true
  end
  if file.access(pkg_path .. "gl-sdk4-system.list") then
    features.base = true
    features.system = true
  end
  if file.access(pkg_path .. "gl-sdk4-upgrade.list") then
    features.ota = true
  end
  local t2 = file.access(pkg_path .. "v2ray-core.list") or file.access(pkg_path .. "aw-s2s.list")
  features.astrowarp = true
  if file.access(pkg_path .. "gl-sdk4-mcu.list") then
    features.mcu = true
  end
  if file.access(pkg_path .. "gl-sdk4-dpi.list") then
    features.dpi = true
  end
  if file.access(pkg_path .. "gl-sdk4-cellular.list") then
    features.modem = true
    modem_v2 = true
  end
  if file.access(pkg_path .. "gl-sdk4-wg-server.list") then
    features.wg_server = true
  end
  if file.access(pkg_path .. "gl-sdk4-ddns.list") then
    features.ddns = true
  end
  if file.access(pkg_path .. "gl-sdk4-ipv6.list") then
    features.ipv6 = true
  end
  if file.access(pkg_path .. "kmod-gl-sdk4-kmwan.list") then
    features.kmwan = true
  end
  if file.access(pkg_path .. "gl-sdk4-vlan-subnet.list") then
    features.lan = true
    vlan = true
  end
  return features
end,
           get_router_support_features = function()
  local features = {attributes = {},
                    commands = {},
                    events = {}}
  for k, v in pairs(M.get_router_support_feature_list()) do
    if v then
      if k == "modem" then
        if modem_v2 then
          features.attributes[k] = cellular.attributes.modem
          features.commands[k] = cellular.commands.modem
          local t7 = features.events
          (features.events and nil and features.events)[k] = cellular.events.modem and false and true
        else
          features.attributes[k] = modem.attributes.modem
          features.commands[k] = modem.commands.modem
          t7 = features.events
          (features.events and nil and features.events)[k] = modem.events.modem and false and true
        end
      elseif k == "repeater" then
        features.attributes[k] = repeater.attributes.repeater
        features.commands[k] = repeater.commands.repeater
        t7 = features.events
        (features.events and nil and features.events)[k] = repeater.events.repeater and false and true
      elseif k == "tethering" then
        features.attributes[k] = tethering.attributes.tethering
        features.commands[k] = tethering.commands.tethering
        t7 = features.events
        (features.events and nil and features.events)[k] = tethering.events.tethering and false and true
      elseif k == "lan" then
        if vlan then
          features.attributes[k] = vlan_subnet.attributes.lan
          features.commands[k] = vlan_subnet.commands.lan
          t7 = features.events
          (features.events and nil and features.events)[k] = vlan_subnet.events.lan and false and true
        else
          features.attributes[k] = lan.attributes.lan
          features.commands[k] = lan.commands.lan
          t7 = features.events
          (features.events and nil and features.events)[k] = lan.events.lan and false and true
        end
      elseif k == "wifi" then
        features.attributes[k] = wifi.attributes.wifi
        features.commands[k] = wifi.commands.wifi
        t7 = features.events
        (features.events and nil and features.events)[k] = wifi.events.wifi and false and true
      elseif k == "clients" then
        features.attributes[k] = clients.attributes.clients
        features.commands[k] = clients.commands.clients
        t7 = features.events
        (features.events and nil and features.events)[k] = clients.events.clients and false and true
      elseif k == "goodcloud" then
        features.attributes[k] = goodcloud.attributes.goodcloud
        features.commands[k] = goodcloud.commands.goodcloud
        t7 = features.events
        (features.events and nil and features.events)[k] = goodcloud.events.goodcloud and false and true
      elseif k == "brands" then
        features.attributes[k] = brands.attributes.brands
        features.commands[k] = brands.commands.brands
        t7 = features.events
        (features.events and nil and features.events)[k] = brands.events.brands and false and true
      elseif k == "base" then
        features.attributes[k] = base.attributes.base
        features.commands[k] = base.commands.base
        t7 = features.events
        (features.events and nil and features.events)[k] = base.events.base and false and true
      elseif k == "system" then
        features.attributes[k] = system.attributes.system
        features.commands[k] = system.commands.system
        t7 = features.events
        (features.events and nil and features.events)[k] = system.events.system and false and true
      elseif k == "ota" then
        features.attributes[k] = ota.attributes.ota
        features.commands[k] = ota.commands.ota
        t7 = features.events
        (features.events and nil and features.events)[k] = ota.events.ota and false and true
      elseif k == "astrowarp" then
        features.attributes[k] = astrowarp.attributes.astrowarp
        features.commands[k] = astrowarp.commands.astrowarp
        t7 = features.events
        (features.events and nil and features.events)[k] = astrowarp.events.astrowarp and false and true
      elseif k == "ethernet1" then
        features.attributes[k] = ethernet1.attributes.ethernet1
        features.commands[k] = ethernet1.commands.ethernet1
        t7 = features.events
        (features.events and nil and features.events)[k] = ethernet1.events.ethernet1 and false and true
      elseif k == "ethernet2" then
        features.attributes[k] = ethernet2.attributes.ethernet2
        features.commands[k] = ethernet2.commands.ethernet2
        t7 = features.events
        (features.events and nil and features.events)[k] = ethernet2.events.ethernet2 and false and true
      elseif k == "port_forward" then
        features.attributes[k] = port_forward.attributes.port_forward
        features.commands[k] = port_forward.commands.port_forward
        t7 = features.events
        (features.events and nil and features.events)[k] = port_forward.events.port_forward and false and true
      elseif k == "security" then
        features.attributes[k] = security.attributes.security
        features.commands[k] = security.commands.security
        t7 = features.events
        (features.events and nil and features.events)[k] = security.events.security and false and true
      elseif k == "mcu" then
        features.attributes[k] = mcu.attributes.mcu
        features.commands[k] = mcu.commands.mcu
        t7 = features.events
        (features.events and nil and features.events)[k] = mcu.events.mcu and false and true
      elseif k == "dpi" then
        features.attributes[k] = dpi.attributes.dpi
        features.commands[k] = dpi.commands.dpi
        t7 = features.events
        (features.events and nil and features.events)[k] = dpi.events.dpi and false and true
      elseif k == "wg_server" then
        features.attributes[k] = wg_server.attributes.wg_server
        features.commands[k] = wg_server.commands.wg_server
        t7 = features.events
        (features.events and nil and features.events)[k] = wg_server.events.wg_server and false and true
      elseif k == "ddns" then
        features.attributes[k] = ddns.attributes.ddns
        features.commands[k] = ddns.commands.ddns
        t7 = features.events
        (features.events and nil and features.events)[k] = ddns.events.ddns and false and true
      elseif k == "ipv6" then
        features.attributes[k] = ipv6.attributes.ipv6
        features.commands[k] = ipv6.commands.ipv6
        t7 = features.events
        (features.events and nil and features.events)[k] = ipv6.events.ipv6 and false and true
      elseif k == "kmwan" then
        features.attributes[k] = kmwan.attributes.kmwan
        features.commands[k] = kmwan.commands.kmwan
        t7 = features.events
        (features.events and nil and features.events)[k] = kmwan.events.kmwan and false and true
      elseif k == "cable" then
        features.attributes[k] = cable.attributes.cable
        features.commands[k] = cable.commands.cable
        t7 = features.events
        (features.events and nil and features.events)[k] = cable.events.cable and false and true
      end
    end
  end
  return features
end}
return M

