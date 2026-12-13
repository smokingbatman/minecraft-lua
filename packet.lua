local stringBuffer = require 'string.buffer'
local Stream = require 'stream'

---@class Packet
---@field length INT
---@field name string
local PACKET_MIXIN = {
	length = 0,
	name = "NULL"
}

---@param socket LuaTCPSocket
---@param csock INT
function PACKET_MIXIN:Read(socket, csock)
	local buff = socket:ReadQueue(csock, self.length, true)

	if buff then
		---@cast buff string.buffer
		self:Decode(Stream(buff))

		return true
	end

	return false
end

---@param socket LuaTCPSocket
---@param csock INT
function PACKET_MIXIN:Write(socket, csock)
	local stream = Stream(stringBuffer.new(tonumber(self.length)))

	self:Encode(stream)

	socket:Write(csock, stream.buffer)
end

---@param stream Stream
function PACKET_MIXIN:Decode(stream)
end

---@param stream Stream
function PACKET_MIXIN:Encode(stream)
end

---@param name string
function Packet(name)
	local packet = {}
	for k, v in pairs(PACKET_MIXIN) do
		packet[k] = v
	end

	packet.name = name
	packet.__index = packet

	return packet
end

return Packet
