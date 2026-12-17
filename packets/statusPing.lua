local Packet   = require 'libs.packet'
local protocol = require 'libs.protocol'
local ffi      = require 'ffi'

ffi.cdef([[
	struct packet_ping {
		int32_t length;
		uint64_t timestamp;
	}
]])

---@class packet_ping_start : Packet
local PACKET = Packet('packet_ping')

function PACKET:Decode(stream)
	self.timestamp = stream:ReadLong()
end

function PACKET:Encode(stream)
	stream:WriteLong(self.timestamp)
end

protocol.addPacket(ffi.metatype('struct packet_ping', PACKET), PACKET.name, protocol.states
	.status, true, true)
