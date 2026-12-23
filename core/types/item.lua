local ffi = require 'ffi'
local mio = require 'libs.mio'
local json = require 'libs.json'
local protocol = require 'libs.protocol'

---@class item_data : ffi.cdata*
---@field id integer
---@field stackSize integer
---@field maxDurability integer
---@field enchantCategoriesCount integer
---@field repairWithCount integer
---@field repairWith integer[]

ffi.cdef([[
	struct item_data {
		uint16_t id; // Protocol independant
		uint16_t stackSize;
		uint16_t maxDurability;
		uint8_t enchantCategoriesCount;
		uint8_t repairWithCount;
		uint16_t repairWith[?];
	}
]])

local item = {}

---@type table<integer, item_data>
item.items = {}

---@type table<integer, string[]>
item.enchantCategories = {}

---Protocol id to protocol-independant id
---This is not fallback, this is 1-to-1 mappings
---@type table<integer, table<integer, integer>>
item.idMappings = {}

---And this IS fallback mappings
---It maps protocol-independant id to some random protocol id
---@type table<integer, table<integer, integer>>
item.fallBackMappings = {}

---Protocol independant id to protocol id
---@type table<integer, table<integer, integer>>
item.inverseIdMappings = {}

---Protocol-independant id to name / name to protocol independant id
---@type table<string|integer, string|integer>
item.nameMappings = {}
item.totalIds = 0

---Name to protocol-independant id (creates it if needed)
---@param name string
---@return integer
function item.registerId(name)
	local id = item.nameMappings[name]
	---@diagnostic disable-next-line: return-type-mismatch
	if id then return id end

	local newId = item.totalIds
	item.totalIds = item.totalIds + 1

	item.nameMappings[newId] = name
	item.nameMappings[name] = newId

	return newId
end

---Name to protocol-independant id
---@param name string
---@return integer
function item.getId(name)
	---@diagnostic disable-next-line: return-type-mismatch
	return item.nameMappings[name]
end

---Protocol-independent id to name
---@param id integer
---@return string
function item.getName(id)
	---@diagnostic disable-next-line: return-type-mismatch
	return item.nameMappings[id]
end

---@param protocolVersion integer
---@param protocolId integer
---@param id integer
function item.registerMapping(protocolVersion, protocolId, id)
	item.idMappings[protocolVersion] = item.idMappings[protocolVersion] or {}
	item.idMappings[protocolVersion][protocolId] = id

	item.inverseIdMappings[protocolVersion] = item.inverseIdMappings[protocolVersion] or {}
	item.inverseIdMappings[protocolVersion][id] = protocolId
end

---@param protocolVersion integer
---@param protocolId integer
function item.mapProtocolId(protocolVersion, protocolId)
	return item.idMappings[protocolVersion] and item.idMappings[protocolVersion][protocolId]
end

---@param protocolVersion integer
---@param id integer
function item.inverseMapProtocolId(protocolVersion, id)
	return item.inverseIdMappings[protocolVersion] and item.inverseIdMappings[protocolVersion][id]
end

---@param tab table
---@param protocolVersion integer
function item.parseProtocol(tab, protocolVersion)
	--- First, we just create/modify the items
	for _, v in ipairs(tab) do
		if v.name then
			local id = item.registerId(v.name)

			if not item.items[id] then
				---@class item_data
				local itemData = ffi.new('struct item_data', v.repairWith and #v.repairWith or 0)
				itemData.id = id

				itemData.stackSize = v.stackSize or 1
				itemData.maxDurability = v.maxDurability or 1
				itemData.enchantCategoriesCount = v.enchantCategories and #v.enchantCategories or 0
				itemData.repairWithCount = v.repairWith and #v.repairWith or 0

				item.items[id] = itemData

				item.enchantCategories[id] = v.enchantCategories
			end

			item.registerMapping(protocolVersion, v.id, id)
		end
	end

	--- Second pass for repairWith stuff
	for _, v in ipairs(tab) do
		if v.name and v.repairWith then
			local itemData = item.items[item.getId(v.name)]

			for k, v1 in ipairs(v.repairWith) do
				itemData.repairWith[k - 1] = item.getId(v1)
			end
		end
	end
end

function item.loadItems()
	for _, v in ipairs(mio.entries('./items')) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) and protocol.allowedProtocols[tonumber(match)] then
			local file = io.open('./items/' .. v)

			if file then
				local tab = json.decode(file:read("*a"))
				item.parseProtocol(tab, tonumber(match) --[[@as integer]])
				print('Loaded items from protocol', tonumber(match))
				file:close()
			end
		end
	end
end

function item.mapFallbacks()
	for i = 0, item.totalIds - 1 do
		for k, v in pairs(item.inverseIdMappings) do -- We cant do this with protocol.allowedProtocols since we dont even know items are present on this protocol lol...
			local mapping = v[i]

			if not mapping then
				item.fallBackMappings[k] = item.fallBackMappings[k] or {}
				item.fallBackMappings[k][i] = v[math.random(0, #v)]
			end
		end
	end
end

function item.load()
	item.loadItems()
	item.mapFallbacks()
end

return item
