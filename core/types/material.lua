local ffi      = require 'ffi'
local protocol = require 'libs.protocol'
local mio      = require 'libs.mio'
local json     = require 'libs.json'
local item     = require 'core.types.item'

---@class material_data : ffi.cdata*
---@field id integer
---@field itemCount integer

ffi.cdef([[
	struct material_data {
		uint8_t id;
		uint8_t itemCount;
	}
]])

local c = ffi.C

---@class material
local material = {}

---@type table<integer, material_data>
material.materials = {}

---@type table<integer|string, integer|string>
material.nameMappings = {}
material.totalIds = 0

---@type table<integer, table<integer, number>>
material.materialData = {}

---Copy paste from item code

---Name to protocol-independant id (creates it if needed)
---@param name string
---@return integer
function material.registerId(name)
	local id = material.nameMappings[name]
	---@diagnostic disable-next-line: return-type-mismatch
	if id then return id end

	local newId = material.totalIds
	material.totalIds = material.totalIds + 1

	material.nameMappings[newId] = name
	material.nameMappings[name] = newId

	return newId
end

---Name to protocol-independant id
---@param name string
---@return integer
function material.getId(name)
	---@diagnostic disable-next-line: return-type-mismatch
	return material.nameMappings[name]
end

---Protocol-independent id to name
---@param id integer
---@return string
function material.getName(id)
	---@diagnostic disable-next-line: return-type-mismatch
	return material.nameMappings[id]
end

function material.parseProtocol(tab, protocolVersion)
	for k, v in pairs(tab) do
		local id = material.registerId(k)

		---@class material_data
		local data = material.materials[id] or ffi.new('struct material_data')

		data.id = id
		material.materialData[id] = material.materialData[id] or {}
		for k1, v1 in pairs(v) do
			if tonumber(k1) then
				local itemId = item.mapProtocolId(protocolVersion, tonumber(k1) --[[@as integer]])
				material.materialData[id][itemId] = v1
			end
		end

		local count = 0
		for _ in pairs(material.materialData[id]) do count = count + 1 end
		data.itemCount = count
	end
end

---@param id integer
---@param itemId integer
function material.getEfficiency(id, itemId)
	local itemData = material.materialData[id]

	return itemData and itemData[itemId]
end

function material.load()
	for _, v in ipairs(mio.entries('./materials')) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) and protocol.allowedProtocols[tonumber(match)] then
			local file = io.open('./materials/' .. v)

			if file then
				local tab = json.decode(file:read("*a"))
				material.parseProtocol(tab, tonumber(match) --[[@as integer]])
				print('Loaded materials from protocol', tonumber(match))
				file:close()
			end
		end
	end
end

return material
