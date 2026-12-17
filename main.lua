local hook     = require 'libs.hooks'
local Socket   = require 'libs.sockets'
local protocol = require 'libs.protocol'
local Network  = require 'core.network.network'
local Login    = require 'core.network.login2'
local item     = require 'core.types.item'
local material = require 'core.types.material'
local json     = require 'libs.json'

local socket   = Socket()
local ffi      = require 'ffi'
socket:Bind('0.0.0.0', 25565)
socket:Listen()
socket:SetBlocking(false)

---@class ffi.C
local c = ffi.C

socket:InitPoll()

socket:SetTimeout(1000 / 50)

protocol.load()

local network = Network(socket)
network:Attach()

local login = Login(network)
login:Attach()

item.load()
material.load()

print(json.encode(material.materialData))

print(item.items, #item.items)
print(item.items[item.getId('netherite_pickaxe')].maxDurability)

while true do
	socket:Update()
	network:Update()
	---Do data
end

socket:Close()

-- mapper .types.packet[2][1].type[2].mappings
-- switch .types.packet[2][2].type[2].fields
-- print(json.encode(obj.handshaking.toServer.types.packet[2][1].type[2].mappings))
