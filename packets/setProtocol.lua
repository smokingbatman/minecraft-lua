local ffi = require('ffi')
local Packet = require 'packet'
local protocol = require 'protocol'

---@class packet_set_protocol : Packet
---@field ProtocolVersion INT
---@field ServerHost POINTER
---@field ServerPort INT
---@field NextState NextState

local PACKET = Packet("packet_set_protocol")

---@enum NextState
PACKET.nextStates = {
	Status = 1,
	Login = 2,
	Transfer = 3
}

ffi.cdef([[
	struct packet_set_protocol {
		int32_t length;
		int32_t ProtocolVersion;
		uint16_t ServerPort;
		int32_t NextState;
		char ServerHost[256];
	}
]])

---@param stream Stream
function PACKET:Decode(stream)
	assert(stream:Length() >= 5, 'stream size < minimum packet_set_protocol size')

	self.ProtocolVersion = stream:ReadVarInt()
	stream:ReadStringAsBuffer(255, self.ServerHost)
	self.ServerPort = stream:ReadUnsignedShort()
	self.NextState = stream:ReadVarInt()
end

protocol.addPacket(ffi.metatype('struct packet_set_protocol', PACKET), 'packet_set_protocol', protocol.states
	.handshaking, true, false)

return PACKET
