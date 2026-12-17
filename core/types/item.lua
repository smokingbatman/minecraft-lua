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

ffi.cdef([[
	struct item_data {
		uint16_t id; // Protocol independant
		uint16_t stackSize;
		uint16_t maxDurability;
		uint8_t enchantCategoriesCount;
		uint8_t repairWithCount;
	}
]])

local item = {}

---@type table<integer, item_data>
item.items = {}

---@type table<integer, string[]>
item.enchantCategories = {}
---@type table<integer, ffi.cdata*>
item.repairWith = {}

---Protocol id to protocol-independant id
---@type table<integer, table<integer, integer>>
item.idMappings = {}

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
			---@class item_data
			local itemData = item.items[id] or ffi.new('struct item_data')

			itemData.id = id

			itemData.stackSize = v.stackSize or 1
			itemData.maxDurability = v.maxDurability or 1
			itemData.enchantCategoriesCount = v.enchantCategories and #v.enchantCategories or 0
			itemData.repairWithCount = v.repairWith and #v.repairWith or 0

			item.items[id] = itemData

			item.enchantCategories[id] = v.enchantCategories

			item.registerMapping(protocolVersion, v.id, id)
		end
	end

	--- Second pass for repairWith stuff
	for _, v in ipairs(tab) do
		if v.name and v.repairWith then
			---
			local arr = ffi.new('uint16_t[?]', #v.repairWith)

			for k, v1 in ipairs(v.repairWith) do
				arr[k - 1] = item.getId(v1)
			end

			item.repairWith[item.getId(v.name)] = arr
		end
	end
end

function item.load()
	local dir = mio.openDir('./items')

	for _, v in ipairs(mio.entries(dir)) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) and protocol.allowedProtocols[tonumber(match)] then
			local file = io.open('./items/' .. v)

			if file then
				print('Loaded items from protocol', tonumber(match))
				local tab = json.decode(file:read("*a"))
				item.parseProtocol(tab, tonumber(match) --[[@as integer]])
			end
		end
	end
end

return item
