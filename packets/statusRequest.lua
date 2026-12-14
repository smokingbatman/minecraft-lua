local Packet = require 'packet'
local protocol = require 'protocol'

---@class packet_ping_start : Packet
local PACKET = Packet('packet_ping_start')

protocol.addPacket(function()
	return setmetatable({}, PACKET)
end, PACKET.name, protocol.states.status, true, false)
