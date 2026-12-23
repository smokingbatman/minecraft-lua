local hook       = require 'libs.hooks'
local Socket     = require 'libs.sockets'
local protocol   = require 'libs.protocol'
local Network    = require 'core.network.network'
local Login      = require 'core.network.login2'
local item       = require 'core.types.item'
local material   = require 'core.types.material'
local json       = require 'libs.json'
local block      = require 'core.types.block'
local blockState = require 'core.types.blockState'

local socket     = Socket()
local ffi        = require 'ffi'
socket:Bind('0.0.0.0', 25565)
socket:Listen()
socket:SetBlocking(false)

---@class ffi.C
local c = ffi.C

socket:InitPoll()
--
socket:SetTimeout(1000 / 50)
--
protocol.load()
--
local network = Network(socket)
network:Attach()
--
local login = Login(network)
login:Attach()

---TODO: Add DEFAULT_DATA_VERSION for stuff like there
item.load()
material.load()
block.load()

local grassBlockId = block.getId('grass_block')

blockState.registerVirtualBlockState(grassBlockId, 'snowy', 1, 'bool', 2)

local snowy = blockState.encodeVirtualBlockState(blockState.virtualBlockStates[grassBlockId], { snowy = true })
local normal = blockState.encodeVirtualBlockState(blockState.virtualBlockStates[grassBlockId], { snowy = false })

print('Snowy', block.toBlockStateId(grassBlockId, snowy, 776))
print('Normal', block.toBlockStateId(grassBlockId, normal, 776))
-- collectgarbage()
--
-- print(json.encode(material.materialData))
--
-- print(block.blocks, #block.blocks)
--
-- print('stone id is:', block.getId('stone'))
-- print('Harvest tools for... stone is:\n-----')
-- for k in pairs(block.harvestTools[block.getId('stone')]) do
-- 	print(k)
-- end
-- print('----\nAnd its hardness is...')
-- print(block.blocks[block.getId('stone')].hardness)
-- print(item.items[item.getId('netherite_pickaxe')].maxDurability)
--
while true do
	socket:Update()
	network:Update()
	---Do data
end
--
socket:Close()
--
-- -- mapper .types.packet[2][1].type[2].mappings
-- -- switch .types.packet[2][2].type[2].fields
-- -- print(json.encode(obj.handshaking.toServer.types.packet[2][1].type[2].mappings))
