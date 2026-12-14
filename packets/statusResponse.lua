local Packet    = require 'packet'
local protocol  = require 'protocol'
local json      = require 'json'

---@class packet_server_info : Packet
local PACKET    = Packet('packet_server_info')
PACKET.Response = ""

---@class stream Stream
function PACKET:Encode(stream)
	stream:WriteString(self.Response)
end

protocol.addPacket(function()
	return setmetatable({}, PACKET)
end, PACKET.name, protocol.states.status, false, true)
