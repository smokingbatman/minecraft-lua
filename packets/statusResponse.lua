local Packet    = require 'libs.packet'
local protocol  = require 'libs.protocol'
local json      = require 'libs.json'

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
