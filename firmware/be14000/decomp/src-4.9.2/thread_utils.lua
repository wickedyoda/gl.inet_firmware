-- Decompiled by cLuaDecompiler (Lua 5.1 to 5.5 Decompiler) --
-- Contact: Coldzer0@protonmail.ch | Discord : Coldzer0 --
-- Copyright (c) 2019 - 2026 --
-- "thread_utils.luac" was compiled with Lua 5.4 --

local log = require("eco.log")
local utils = require("cloud.utils")
local ubus = require("eco.ubus")
local M = {get_joiner_list = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_joiner_list")
  if data == nil then
    return result
  end
  for i = 1, #data.DeviceList do
    result[i] = {}
    result[i].eui64 = data.DeviceList[i].EUI64
    result[i].status = data.DeviceList[i].Status
    result[i].add_time = data.DeviceList[i].AddTime
    result[i].pskd = data.DeviceList[i].PSKd
  end
  return result
end,
           get_network_config = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_status")
  if data == nil then
    return result
  end
  result.rcp = {}
  result.rcp.eui64 = data.RCP.EUI64
  result.rcp.state = data.RCP.State
  result.rcp.rloc16 = string.format("0x%04x", data.RCP.Rloc16)
  result.rcp.rcp_version = data.RCP.RCPVersion
  result.rcp.ext_address = data.RCP.ExtAddress
  result.rcp.tx_power = data.RCP.TXPower
  result.network = {}
  result.network.ext_panid = data.Network.ExtPanId
  result.network.active_timestamp = data.Network.ActiveTimestamp
  result.network.pskc = data.Network.PSKc
  result.network.passphrase = data.Network.Passphrase
  result.network.ipv6 = data.Network.IPv6
  result.network.panid = string.format("0x%04x", data.Network.PanId)
  result.network.mesh_local_prefix = data.Network.MeshLocalPrefix
  result.network.network_key = data.Network.NetworkKey
  result.network.channel = data.Network.Channel
  result.network.on_mesh_prefix = data.Network.OnMeshPrefix
  result.network.active_dataset = data.Network.ActiveDataset
  result.network.network_name = data.Network.NetworkName
  result.network.border_agent_id = data.Network.BorderAgentID
  if data.Network.LeaderData ~= nil then
    result.network.leader_data = {}
    result.network.leader_data.data_version = data.Network.LeaderData.DataVersion
    result.network.leader_data.leader_router_id = data.Network.LeaderData.LeaderRouterId
    result.network.leader_data.stable_data_version = data.Network.LeaderData.StableDataVersion
    result.network.leader_data.weighting = data.Network.LeaderData.Weighting
    result.network.leader_data.partition_id = data.Network.LeaderData.PartitionId
  end
  result.srp = {}
  result.srp.server_state = data.SRP.ServerState
  result.srp.server_domain = data.SRP.ServerDomain
  result.commissioner = {}
  result.commissioner.state = data.Commissioner.State
  result.commissioner.device_list = {}
  result.commissioner.device_list = M.get_joiner_list()
  result.otbr_version = data.OTBRVersion
  result.openthread_version_api = data.OpenThreadVersionAPI
  result.thread_version = data.ThreadVersion
  return result
end,
           get_network_data = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_network_data")
  if data == nil then
    return result
  end
  for i = 1, #data do
    result[i] = {}
    result[i].ext_address = data[i].ExtAddress
    result[i].name = data[i].Name
    result[i].rloc16 = string.format("0x%04x", data[i].Rloc16)
    result[i].version = data[i].Version
    result[i].is_leader = data[i].IsLeader
    result[i].is_border_router = data[i].IsBorderRouter
    result[i].is_this_device = data[i].IsThisDevice
    result[i].ip6_address_list = data[i].IP6AddressList
    result[i].neighbor_router_table = {}
    for m = 1, #data[i].NeighborRouterTable do
      result[i].neighbor_router_table[m] = {}
      result[i].neighbor_router_table[m].ext_address = data[i].NeighborRouterTable[m].ExtAddress
      result[i].neighbor_router_table[m].rloc16 = string.format("0x%04x", data[i].NeighborRouterTable[m].Rloc16)
      result[i].neighbor_router_table[m].connection_time = data[i].NeighborRouterTable[m].ConnectionTime
      result[i].neighbor_router_table[m].frame_error_rate = data[i].NeighborRouterTable[m].FrameErrorRate
      result[i].neighbor_router_table[m].last_rssi = data[i].NeighborRouterTable[m].LastRssi
      result[i].neighbor_router_table[m].link_margin = data[i].NeighborRouterTable[m].LinkMargin
      result[i].neighbor_router_table[m].version = data[i].NeighborRouterTable[m].Version
      result[i].neighbor_router_table[m].avg_rssi = data[i].NeighborRouterTable[m].AvgRssi
      result[i].neighbor_router_table[m].message_error_rate = data[i].NeighborRouterTable[m].MessageErrorRate
    end
    result[i].child_table = {}
    for n = 1, #data[i].ChildTable do
      result[i].child_table[n] = {}
      result[i].child_table[n].name = data[i].ChildTable[n].Name
      result[i].child_table[n].ext_address = data[i].ChildTable[n].ExtAddress
      result[i].child_table[n].rloc16 = string.format("0x%04x", data[i].ChildTable[n].Rloc16)
      result[i].child_table[n].version = data[i].ChildTable[n].Version
      result[i].child_table[n].avg_rssi = data[i].ChildTable[n].AvgRssi
      result[i].child_table[n].connection_time = data[i].ChildTable[n].ConnectionTime
      result[i].child_table[n].csl_channel = data[i].ChildTable[n].CslChannel
      result[i].child_table[n].csl_period = data[i].ChildTable[n].CslPeriod
      result[i].child_table[n].csl_sync = data[i].ChildTable[n].CslSync
      result[i].child_table[n].device_type = data[i].ChildTable[n].DeviceType
      result[i].child_table[n].frame_error_rate = data[i].ChildTable[n].FrameErrorRate
      result[i].child_table[n].message_error_rate = data[i].ChildTable[n].MessageErrorRate
      result[i].child_table[n].ip6_address_list = data[i].ChildTable[n].IP6AddressList
      result[i].child_table[n].is_border_router = data[i].ChildTable[n].IsBorderRouter
      result[i].child_table[n].is_this_device = data[i].ChildTable[n].IsThisDevice
      result[i].child_table[n].last_rssi = data[i].ChildTable[n].LastRssi
      result[i].child_table[n].link_margin = data[i].ChildTable[n].LinkMargin
      result[i].child_table[n].age = data[i].ChildTable[n].Age
      result[i].child_table[n].csl_timerout = data[i].ChildTable[n].CslTimeout
      result[i].child_table[n].mode = {}
      result[i].child_table[n].mode.rx_on_when_idle = data[i].ChildTable[n].Mode.RxOnWhenIdle
      result[i].child_table[n].mode.device_type = data[i].ChildTable[n].Mode.DeviceType
      result[i].child_table[n].mode.network_data = data[i].ChildTable[n].Mode.NetworkData
    end
  end
  return result
end,
           get_leader_data = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_status")
  if data == nil then
    return result
  end
  if data.Network.LeaderData ~= nil then
    result.data_version = data.Network.LeaderData.DataVersion
    result.leader_router_id = data.Network.LeaderData.LeaderRouterId
    result.stable_data_version = data.Network.LeaderData.StableDataVersion
    result.weighting = data.Network.LeaderData.Weighting
    result.partition_id = data.Network.LeaderData.PartitionId
  else
    log.err("No leader data.")
  end
  return result
end,
           get_buffer_info = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_buffer_info")
  if data == nil then
    return result
  end
  result.total_buffers = data.TotalBuffers
  result.free_buffers = data.FreeBuffers
  result.max_used_buffers = data.MaxUsedBuffers
  result.application_coap_queue = data.ApplicationCoapQueue
  result.coap_secure_queue = data.CoapSecureQueue
  result.coap_queue = data.CoapQueue
  result.mpl_queue = data.MplQueue
  result.ip6_queue = data.Ip6Queue
  result.mle_queue = data.MleQueue
  result["6lo_reassembly_queue"] = data["6loReassemblyQueue"]
  result["6lo_send_queue"] = data["6loSendQueue"]
  return result
end,
           get_commissioning_status = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_commissioning_status")
  if data == nil then
    return result
  end
  result.state = data.State
  return result
end,
           get_srp_server_config = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_srp_server_config")
  if data == nil then
    return result
  end
  result.sequence_number = data.SeqNum
  result.enabled = data.Enable
  result.min_lease = data.MinLease
  result.max_lease = data.MaxLease
  result.max_key_lease = data.MaxKeyLease
  result.min_key_lease = data.MinKeyLease
  result.domain_name = data.DomainName
  return result
end,
           get_srp_server_service = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_srp_server_service").Services
  if data == nil then
    return result
  end
  for i = 1, #data do
    result[i] = {}
    result[i].deleted = data[i].Deleted
    result[i].address = data[i].Address
    result[i].lease = data[i].Lease
    result[i].key_lease = data[i].KeyLease
    result[i].host = data[i].Host
    result[i].port = data[i].Port
    result[i].txt = data[i].TXT
    result[i].weight = data[i].Weight
    result[i].instance_name = data[i].InstanceName
    result[i].priority = data[i].Priority
    result[i].subtypes = data[i].Subtypes
    result[i].ttl = data[i].Ttl
  end
  return result
end,
           get_nat64_status = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_nat64_status")
  if data == nil then
    return result
  end
  result.translator = data.Translator
  result.prefix_manager = data.PrefixManager
  result.mappings = data.Mappings
  result.enabled = data.Enable
  result.cidr = data.Cidr
  return result
end,
           get_bbr_status = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_bbr_status")
  if data == nil then
    return result
  end
  result.mlr_timeout = data.MlrTimeout
  result.enabled = data.Enable
  result.reregistration_delay = data.ReregistrationDelay
  result.state = data.State
  result.sequence_number = data.SequenceNumber
  result.jitter = data.Jitter
  result.ifnames = data.Ifnames
  result.ifname = data.Ifname
  return result
end,
           get_topology_refresh_state = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_keep_refresh_state")
  if data == nil then
    return result
  end
  result.enabled = data.Enable
  return result
end,
           get_device_list = function()
  local result = {}
  local data = utils.call_rpc("otbr", "get_device_list")
  if data == nil then
    return result
  end
  result.device_list = {}
  for i = 1, #data.DeviceList do
    result.device_list[i] = {}
    result.device_list[i].version = data.DeviceList[i].Version
    result.device_list[i].add_time = data.DeviceList[i].AddTime
    result.device_list[i].add_time = result.device_list[i].add_time * 1000
    result.device_list[i].last_update = data.DeviceList[i].LastUpdate
    result.device_list[i].last_update = result.device_list[i].last_update * 1000
    result.device_list[i].is_child = data.DeviceList[i].IsChild
    result.device_list[i].is_this_device = data.DeviceList[i].IsThisDevice
    result.device_list[i].rloc16 = data.DeviceList[i].Rloc16
    result.device_list[i].ext_address = data.DeviceList[i].ExtAddress
    result.device_list[i].is_border_router = data.DeviceList[i].IsBorderRouter
    result.device_list[i].is_leader = data.DeviceList[i].IsLeader
    result.device_list[i].name = data.DeviceList[i].Name
    result.device_list[i].is_online = data.DeviceList[i].IsOnline
    result.device_list[i].rloc16s = data.DeviceList[i].Rloc16s
    result.device_list[i].ip6_address_list = data.DeviceList[i].IP6AddressList
    result.device_list[i].vendor_name = data.DeviceList[i].VendorName
    result.device_list[i].product_name = data.DeviceList[i].ProductName
    result.device_list[i].device_type = data.DeviceList[i].DeviceType
    if data.DeviceList[i].Location ~= nil then
      result.device_list[i].location = data.DeviceList[i].Location
    end
    result.device_list[i].srp_client_service = {}
    result.device_list[i].srp_client_service.deleted = data.DeviceList[i].SrpService.Deleted
    result.device_list[i].srp_client_service.address = data.DeviceList[i].SrpService.Address
    result.device_list[i].srp_client_service.lease = data.DeviceList[i].SrpService.Lease
    result.device_list[i].srp_client_service.key_lease = data.DeviceList[i].SrpService.KeyLease
    result.device_list[i].srp_client_service.host = data.DeviceList[i].SrpService.Host
    result.device_list[i].srp_client_service.port = data.DeviceList[i].SrpService.Port
    result.device_list[i].srp_client_service.txt = data.DeviceList[i].SrpService.TXT
    result.device_list[i].srp_client_service.weight = data.DeviceList[i].SrpService.Weight
    result.device_list[i].srp_client_service.instance_name = data.DeviceList[i].SrpService.InstanceName
    result.device_list[i].srp_client_service.priority = data.DeviceList[i].SrpService.Priority
    result.device_list[i].srp_client_service.subtypes = data.DeviceList[i].SrpService.Subtypes
    result.device_list[i].srp_client_service.ttl = data.DeviceList[i].SrpService.Ttl
    result.device_list[i].mode = {}
    result.device_list[i].mode.network_data = data.DeviceList[i].Mode.Networkdata
    result.device_list[i].mode.device_type = data.DeviceList[i].Mode.DeviceType
    result.device_list[i].mode.rx_on_when_idle = data.DeviceList[i].Mode.RxOnWhenIdle
  end
  return result.device_list
end,
           start_thread = function()
  return utils.call_rpc("otbr", "start").err_code
end,
           stop_thread = function()
  return utils.call_rpc("otbr", "stop").err_code
end,
           set_tx_power = function(set)
  local data = {TXPower = set.tx_power}
  return utils.call_rpc("otbr", "set_txpower", data).err_code
end,
           set_config = function(set)
  local data = {}
  for k, v in pairs(set) do
    if k == "network_name" then
      data.NetworkName = v
    elseif k == "network_key" then
      data.NetworkKey = v
    elseif k == "panid" then
      local t10 = string.find(v, "0x") == nil and string.find(v, "0X")
      data.PanId = v
    elseif k == "channel" then
      data.Channel = v
    elseif k == "ext_panid" then
      data.ExtPanId = v
    elseif k == "passphrase" then
      data.Passphrase = v
    end
  end
  return utils.call_rpc("otbr", "set_config", data).err_code
end,
           set_srp_server_config = function(set)
  local data = {}
  for k, v in pairs(set) do
    if k == "seq_num" then
      data.SeqNum = v
    elseif k == "enabled" then
      data.Enable = v
    elseif k == "min_key_lease" then
      data.MinKeyLease = v
    elseif k == "max_key_lease" then
      data.MaxKeyLease = v
    elseif k == "min_lease" then
      data.MinLease = v
    elseif k == "max_lease" then
      data.MaxLease = v
    elseif k == "domain_name" then
      data.DomainName = v
    end
  end
  return utils.call_rpc("otbr", "set_srp_server_config", data).err_code
end,
           set_bbr_config = function(set)
  local data = {}
  for k, v in pairs(set) do
    if k == "enabled" then
      data.Enable = v
    elseif k == "ifname" then
      data.IfName = v
    end
  end
  if set.enabled == nil then
    local bbr_state = ubus.call("otbr", "bbrstatus").State
    if bbr_state == "Disabled" then
      data.Enable = false
    else
      data.Enable = true
    end
  end
  return utils.call_rpc("otbr", "set_bbr_config", data).err_code
end,
           set_nat64_config = function(set)
  local data = {Enable = set.enabled}
  return utils.call_rpc("otbr", "set_nat64_config", data).err_code
end,
           join_thread_nwk = function(params)
  local data = {CredentialType = params.credential_type,
                NetworkKey = params.network_key,
                Channel = params.channel,
                PanId = params.panid,
                NetworkName = params.network_name,
                PSKd = params.pskd}
  return utils.call_rpc("otbr", "join", data).err_code
end,
           set_device_name = function(params)
  local data = {ExtAddress = params.ext_address,
                Name = params.name}
  return utils.call_rpc("otbr", "set_device_name", data).err_code
end,
           set_topology_refresh_state = function(params)
  local data = {Enable = params.enabled}
  return utils.call_rpc("otbr", "set_keep_refresh_state", data).err_code
end}
return M

