local hook     = require 'hooks'
local Socket   = require 'sockets'
local protocol = require 'protocol'
local Network  = require 'network'
local json     = require 'json'

local socket   = Socket()
local ffi      = require 'ffi'
socket:Bind('0.0.0.0', 25565)
socket:Listen()
socket:SetBlocking(false)

---@class ffi.C
local c = ffi.C

socket:InitPoll()

socket:SetTimeout(1000 / 50)

protocol.loadMappings()
protocol.loadPackets()

local network = Network(socket)
network:Attach()

print(json.encode(protocol.mappings))
while true do
	socket:Update()
	network:Update()
	-- print(socket.pollsize)
	---Do data
end

socket:Close()

-- mapper .types.packet[2][1].type[2].mappings
-- switch .types.packet[2][2].type[2].fields
-- print(json.encode(obj.handshaking.toServer.types.packet[2][1].type[2].mappings))
