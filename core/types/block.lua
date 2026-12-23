local ffi        = require 'ffi'
local mio        = require 'libs.mio'
local protocol   = require 'libs.protocol'
local json       = require 'libs.json'
local material   = require 'core.types.material'
local item       = require 'core.types.item'
local new        = require 'table.new'
local blockState = require 'core.types.blockState'

---@class item_drop_data : ffi.cdata*
---@field itemId integer
---@field percentage integer
---@field count integer

---@class block_data : ffi.cdata*
---@field hardness number
---@field resistance number
---@field boundingBox integer
---@field id integer
---@field materialId integer
---@field stateBits integer
---@field harvestToolsCount integer
---@field emitLight integer
---@field filterLight integer
---@field diggable boolean
---@field transparent boolean
---@field dropCount integer
---@field drops item_drop_data[]

ffi.cdef([[
	enum block_bounding_box {
		BB_EMPTY,
		BB_BLOCK
	};

	struct item_drop_data {
		uint16_t itemId; // Item id to drop
		uint8_t percentage; // 0-100
		uint8_t count; // how many items should be dropped
	};

	struct block_data { // Protocol-independant
		double hardness; // Hardness of block
		double resistance; // Blast res.
		enum block_bounding_box boundingBox;
		uint16_t id; // protocol-independant
		uint16_t materialId; // Protocol independant material id (or 0 = no material)
		uint8_t stateBits; // Max block state bits (between ALL protocols). 0 = no states at all. This is VIRTUAL state bits, not actual states
		//Harvest items are in hash-map!
		uint8_t harvestToolsCount; // Count of items ids that lead to dropping SOMETHING if that block is mined with :D
		uint8_t emitLight; // What light level does this block EMIT
		uint8_t filterLight; // How many light level should be subtracted;
		bool diggable; // Can ya dig this block
		bool transparent; // Prolly same for filter light but for mob LOS?
		uint8_t dropCount; // How many item_data can be dropped though
		struct item_drop_data drops[?];
	};
]])

---@class ffi.C
---@field BB_EMPTY integer
---@field BB_BLOCK integer
local c = ffi.C

---@enum bbLookup
local bbLookup = {
	empty = c.BB_EMPTY,
	block = c.BB_BLOCK,
	default = c.BB_EMPTY
}

---Registry / tools for protocol independant block data
---@class block
local block = {}

---@type table<integer, block_data>
block.blocks = {}
block.totalIds = 0

---@type table<integer, table<integer, integer>>
block.idMappings = {}
---@type table<integer, table<integer, integer>>
block.inverseIdMappings = {}

---It maps protocol-independant id to some random protocol id
---@type table<integer, table<integer, integer>>
block.fallBackMappings = {}

---@type table<integer, integer[]>
block.harvestTools = {}

---Maps names to independant id
---@type table<string|integer, string|integer>
block.nameMappings = {}
---Maps old name to new name
---@type table<string, string>
block.oldNameMappings = {}

---@type table<integer, table<integer, integer>>
block.blockStateMinIds = {}

---@param tab table
---@param protocolVersion integer
function block.parseProtocol(tab, protocolVersion)
	for _, v in ipairs(tab) do
		if v.name then
			local name = block.oldNameMappings[v.name] or v.name
			local id = block.registerId(name)

			if not block.blocks[id] then
				local dropCount = v.drops and #v.drops or 0

				---@class block_data
				local blockData = ffi.new('struct block_data', dropCount)

				blockData.hardness = v.hardness
				blockData.resistance = v.resistance
				blockData.boundingBox = bbLookup[v.boundingBox or 'default'] or bbLookup.default
				blockData.id = id
				blockData.materialId = material.getId(v.material)
				blockData.stateBits = 0 -- TODO: Add state bits
				blockData.emitLight = v.emitLight
				blockData.filterLight = v.filterLight
				blockData.diggable = v.diggable or false
				blockData.transparent = v.transparent or false
				blockData.dropCount = dropCount

				for i = 1, dropCount do
					local dropData = blockData.drops[i - 1]

					dropData.count = 1
					dropData.percentage = 100
					dropData.itemId = item.mapProtocolId(protocolVersion, v.drops[i])
				end

				local count = 0
				for _ in pairs(v.harvestTools or {}) do
					count = count + 1
				end

				blockData.harvestToolsCount = count

				if count > 0 then
					local arr = new(0, count)

					for k in pairs(v.harvestTools or {}) do
						arr[item.mapProtocolId(protocolVersion, tonumber(k) or 0)] = true
					end

					block.harvestTools[id] = arr
				end

				block.blocks[id] = blockData
			end

			if v.states and #v.states > 0 then
				for k, v1 in ipairs(v.states) do
					blockState.registerProtocolBlockState(protocolVersion, id, v1.name, k, v1.type, v1.num_values,
						v1.values)
				end
			end

			---Now we map protocol id to protocol-independant id
			block.registerMapping(protocolVersion, v.id, id, v.minStateId)
		end
	end
end

function block.loadBlocks()
	for _, v in ipairs(mio.entries('./blocks')) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) and protocol.allowedProtocols[tonumber(match)] then
			local file = io.open('./blocks/' .. v)

			if file then
				local tab = json.decode(file:read("*a"))
				block.parseProtocol(tab, tonumber(match) --[[@as integer]])
				print('Loaded blocks from protocol', tonumber(match))
				file:close()
			end
		end
	end
end

function block.mapFallbacks()
	for i = 0, block.totalIds - 1 do
		for k, v in pairs(block.inverseIdMappings) do
			local mapping = v[i]

			if not mapping then
				block.fallBackMappings[k] = block.fallBackMappings[k] or {}
				block.fallBackMappings[k][i] = v[math.random(0, #v)]
			end
		end
	end
end

---Map old to new name
---Pretty much will be used for "The Flattening" stuff if we ever decide to support it
---@param old string
---@param name string
function block.mapName(old, name)
	block.oldNameMappings[old] = name
end

---Name to protocol-independant id (creates it if needed)
---@param name string
---@return integer
function block.registerId(name)
	local id = block.nameMappings[name]
	---@diagnostic disable-next-line: return-type-mismatch
	if id then return id end

	local newId = block.totalIds
	block.totalIds = block.totalIds + 1

	block.nameMappings[newId] = name
	block.nameMappings[name] = newId

	return newId
end

---Name to protocol-independant id
---@param name string
---@return integer
function block.getId(name)
	---@diagnostic disable-next-line: return-type-mismatch
	return block.nameMappings[name]
end

---Protocol-independent id to name
---@param id integer
---@return string
function block.getName(id)
	---@diagnostic disable-next-line: return-type-mismatch
	return block.nameMappings[id]
end

---@param protocolVersion integer
---@param protocolId integer
---@param id integer
---@param minStateId integer
function block.registerMapping(protocolVersion, protocolId, id, minStateId)
	block.idMappings[protocolVersion] = block.idMappings[protocolVersion] or {}
	block.idMappings[protocolVersion][protocolId] = id

	block.inverseIdMappings[protocolVersion] = block.inverseIdMappings[protocolVersion] or {}
	block.inverseIdMappings[protocolVersion][id] = protocolId

	block.blockStateMinIds[protocolVersion] = block.blockStateMinIds[protocolVersion] or {}
	block.blockStateMinIds[protocolVersion][id] = minStateId
end

---@param protocolVersion integer
---@param protocolId integer
function block.mapProtocolId(protocolVersion, protocolId)
	return block.idMappings[protocolVersion] and block.idMappings[protocolVersion][protocolId]
end

---@param protocolVersion integer
---@param id integer
function block.inverseMapProtocolId(protocolVersion, id)
	return block.inverseIdMappings[protocolVersion] and block.inverseIdMappings[protocolVersion][id]
end

---@param blockId integer
---@param blockStateNum integer
---@param protocolVersion integer
local function getMetaData(blockId, blockStateNum, protocolVersion)
	local virtualBlockState = blockState.virtualBlockStates[blockId]

	if not virtualBlockState then
		return 0
	end

	local protocolBlockState = blockState.protocolBlockStates[protocolVersion][blockId]
	if not protocolBlockState then
		return 0
	end

	return blockState.convertBlockState(protocolBlockState, virtualBlockState, blockStateNum)
end

---@param blockId integer
---@param blockStateNum integer
---@param protocolVersion integer
function block.toBlockStateId(blockId, blockStateNum, protocolVersion)
	if block.fallBackMappings[protocolVersion] and block.fallBackMappings[protocolVersion][blockId] then
		local fallbackMapped = block.fallBackMappings[protocolVersion][blockId]
		---Encode it as minId state
		local minId = block.blockStateMinIds[protocolVersion] and block.blockStateMinIds[protocolVersion]
			[fallbackMapped] or 0

		return minId
	end

	local metaData = getMetaData(blockId, blockStateNum, protocolVersion)
	local minId = block.blockStateMinIds[protocolVersion] and block.blockStateMinIds[protocolVersion][blockId] or 0

	return metaData + minId
end

function block.load()
	block.loadBlocks()
	block.mapFallbacks() -- For stuff in what we dont have data on (Like 26.3)
end

return block
