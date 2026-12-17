local stringBuffer = require 'string.buffer'
local Stream = require 'libs.stream'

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
	if self.length <= 0 then
		return true
	end

	local buff = socket:ReadQueue(csock, self.length, true)

	if buff then
		---@cast buff string.buffer
		self:Decode(Stream(buff))

		return true
	end

	return false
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
