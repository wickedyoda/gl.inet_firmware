-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "brands.luac" was compiled with Lua 5.4 --

local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local uci = require("uci")
local M = {attributes = {},
           commands = {},
           events = {}}
local ERROR_CODE_INVALID_PARAMETER = 7
M.attributes.brands = {get_callback = function()
  local c = uci.cursor()
  local brands = {}
  local t2 = {}
  t2.icon = {}
  t2.logo = {}
  brands.config = t2
  brands.config.enterprise_name = c:get("glconfig", "brand", "enterprise_name") or ""
  brands.config.copyright = c:get("glconfig", "brand", "copyright") or ""
  brands.config.official_website = c:get("glconfig", "brand", "official_website") or ""
  brands.config.icon.url = c:get("glconfig", "brand", "icon_url") or ""
  brands.config.icon.md5 = c:get("glconfig", "brand", "icon_md5") or ""
  brands.config.logo.url = c:get("glconfig", "brand", "logo_url") or ""
  brands.config.logo.md5 = c:get("glconfig", "brand", "logo_md5") or ""
  brands.config.local_domain = c:get("dhcp", "@domain[0]", "name") or ""
  return brands
end,
                       set_callback = function(values)
  if not values then
    return ERROR_CODE_INVALID_PARAMETER
  end
  local config = values.config
  local c = uci.cursor()
  local is_2b = utils.device_is_2b()
  if is_2b then
    c:set("glconfig", "brand", "service")
    if type(config.icon) == "table" and type(config.icon.url) == "string" then
      c:set("glconfig", "brand", "icon_url", config.icon.url)
      c:set("glconfig", "brand", "icon_md5", config.icon.md5 or "")
    end
    if type(config.logo) == "table" and type(config.logo.url) == "string" then
      c:set("glconfig", "brand", "logo_url", config.logo.url)
      c:set("glconfig", "brand", "logo_md5", config.logo.md5 or "")
    end
    if type(config.enterprise_name) == "string" then
      c:set("glconfig", "brand", "enterprise_name", config.enterprise_name)
    end
    if type(config.copyright) == "string" then
      c:set("glconfig", "brand", "copyright", config.copyright)
    end
    if type(config.official_website) == "string" then
      c:set("glconfig", "brand", "official_website", config.official_website)
    end
    c:commit("glconfig")
    os.execute("/etc/init.d/gl-update-logo stop")
    os.execute("/etc/init.d/gl-update-logo start")
  end
  if config.local_domain then
    c:set("dhcp", "@domain[0]", "name", config.local_domain)
    c:set("dhcp", "@domain[1]", "name", config.local_domain)
    c:commit("dhcp")
    ubus.call("network", "reload", {})
    os.execute("/etc/init.d/dnsmasq restart")
    ubus.call("gl-cloud", "alive")
  end
  ubus.send("gl-cloud", {feature = "brands"})
  return 0
end}
M.commands.brands = {}
M.events.brands = {}
return M

