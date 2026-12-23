local new = require('table.new')

----SYNOPSIS:
---There are currently maximum 1349 blockstate variants per block
---Meaning that maximum blockstate bits per block are.... 12bits (4k blockstates per block)
---Dunno if it ever gonna change
---But i bet it wont...

---@class blockState
local blockState = {}

---Basically a cache for blockstates that are LITERALLY identical.
---Made for memory reasons + easier comparing between two blockstates (not by values, but by references)
---For my paranoia, it'll be weak table
---@type table<BLOCK_STATE, true>
blockState.blockStates = setmetatable({}, { __mode = "k" })

---@class BLOCK_STATES
---@field [string] BLOCK_STATE # Block state data
---@field [integer] string #Block state name

---@type table<integer, BLOCK_STATES>
blockState.virtualBlockStates = {}

---@type table<integer, table<integer, BLOCK_STATES>>
blockState.protocolBlockStates = {}

---@alias BLOCK_STATE_TYPES "enum"|"int"|"bool"

---Basically a block state
---@class BLOCK_STATE
---@field type BLOCK_STATE_TYPES
---@field numValues integer
---@field values string[]? // Only for enum
---@field forcedValue integer // Force encode value as this. Basically made for blocks that were separated.

---@param tab1 table?
---@param tab2 table?
local function compare(tab1, tab2)
	if type(tab1) ~= type(tab2) then return false end -- something nil but other not
	if not tab1 then return true end               -- both are nil
	if #tab1 ~= #tab2 then return false end        -- both are tabs, check length then...

	---@cast tab2 -?
	for i = 1, #tab1 do
		if tab1[i] ~= tab2[i] then return false end
	end

	return true
end

---Protocol independant block state
---@param type BLOCK_STATE_TYPES
---@param numValues integer
---@param values string[]?
---@param forcedValue integer?
---@return BLOCK_STATE
function blockState.createBlockState(type, numValues, values, forcedValue)
	for k in pairs(blockState.blockStates) do
		if k.type == type and k.numValues == numValues and compare(k.values, values) and k.forcedValue == forcedValue then
			return k
		end
	end

	local obj = {
		type = type,
		numValues = numValues,
		values = values,
		forcedValue = forcedValue
	}

	blockState.blockStates[obj] = true

	return obj
end

-- Block's blockstates = {
--     [string blockStateName] = blockStateData
--     [integer place] = blockStateName
-- }

---If protocol blockstate literally equals virtual blockstate then we wont rebuild blockstate
---If it differs, we rebuild it from data we try to get....

---@param blockId integer
---@param name string
---@param id integer #Place of blockstate (0 = first, 1 = second, 2 = third, etc.)
---@param type any
---@param numValues any
---@param values any
function blockState.registerVirtualBlockState(blockId, name, id, type, numValues, values)
	blockState.virtualBlockStates[blockId] = blockState.virtualBlockStates[blockId] or {}

	blockState.virtualBlockStates[blockId][id] = name
	blockState.virtualBlockStates[blockId][name] = blockState.createBlockState(type, numValues, values)
end

---@param protocolVersion integer
---@param blockId integer
---@param name string
---@param id integer
---@param type BLOCK_STATE_TYPES
---@param numValues integer
---@param values string[]?
---@param forcedValue integer?
function blockState.registerProtocolBlockState(protocolVersion, blockId, name, id, type, numValues, values, forcedValue)
	blockState.protocolBlockStates[protocolVersion] = blockState.protocolBlockStates[protocolVersion] or {}
	blockState.protocolBlockStates[protocolVersion][blockId] = blockState.protocolBlockStates[protocolVersion][blockId] or
		{}

	blockState.protocolBlockStates[protocolVersion][blockId][id] = name
	blockState.protocolBlockStates[protocolVersion][blockId][name] = blockState.createBlockState(type, numValues, values,
		forcedValue)
end

---Encode virtual blockstate data as number
---@param blockStates BLOCK_STATES
---@param values (boolean|string|integer)[]
function blockState.encodeVirtualBlockState(blockStates, values)
	local num = 0
	local mult = 1
	for k, v in ipairs(blockStates) do
		local blockStateData = blockStates[v]
		if blockStateData.type == "bool" then
			num = num + mult * (values[v] and 1 or 0)
		else
			local value = tostring(values[v])

			for k1, v1 in ipairs(blockStateData.values) do
				if v1 == value then
					num = num + mult * (k1 - 1)
					break
				end
			end
		end
		mult = mult * blockStateData.numValues
	end

	return num
end

---@param blockStates BLOCK_STATES
---@param value integer
---@return {[string] : integer}
function blockState.decodeVirtualBlockState(blockStates, value)
	local val = new(0, #blockStates)

	local virtMult = 1
	for k, v in ipairs(blockStates) do
		local blockStateData = blockStates[v]

		val[v] = math.floor(value / virtMult) % blockStateData.numValues
		virtMult = virtMult * blockStateData.numValues
	end

	return val
end

---@param blockStates1 BLOCK_STATES
---@param blockStates2 BLOCK_STATES
---@return boolean
local function compareBlockStates(blockStates1, blockStates2)
	if #blockStates1 ~= #blockStates2 then return false end

	for k, v in ipairs(blockStates1) do
		if blockStates2[k] ~= v or blockStates1[v] ~= blockStates2[v] then
			return false
		end
	end

	return true
end

---Tries to convert virtual blockstate data as protocol's blockstate
---Keep in mind it doesnt return real blockstate id (you have to add it to protocol's minBlockStateId)
---@param protocolBlockStates BLOCK_STATES
---@param virtualBlockStates BLOCK_STATES
---@param virtualBlockStateValue integer
function blockState.convertBlockState(protocolBlockStates, virtualBlockStates, virtualBlockStateValue)
	if compareBlockStates(protocolBlockStates, virtualBlockStates) then
		return virtualBlockStateValue
	end -- Dont convert it, they are the same

	local num = 0
	local mult = 1
	for _, v in ipairs(protocolBlockStates) do
		local blockStateData = protocolBlockStates[v]
		local virtualBlockStateData = virtualBlockStates[v]

		if blockStateData.forcedValue then
			num = num + mult * blockStateData.forcedValue
		elseif virtualBlockStateData and virtualBlockStateData.numValues == blockStateData.numValues and virtualBlockStateData.type == blockStateData.type then
			-- Check place of that blockstate
			local virtMult = 1

			for _, v1 in ipairs(virtualBlockStates) do
				if v1 == v then
					break
				end

				virtMult = virtMult * virtualBlockStates[v1].numValues
			end

			local value = math.floor(virtualBlockStateValue / virtMult) % virtualBlockStateData.numValues
			num = num + mult * value
		end

		mult = mult * blockStateData.numValues
	end

	return num
end

return blockState
