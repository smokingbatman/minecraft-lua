local ffi = require 'ffi'

ffi.cdef([[
	enum block_bounding_box {
		EMPTY,
		BLOCK
	};

	enum block_state_type {
		ENUM, // "enum",
		BOOL, // "bool",
		INT // "int"
	};

	struct block_state { // Protocol dependant
		enum block_state_type type;
		uint16_t id;
		uint16_t numValues;
		char name[64];
	};

	struct block_data { // Protocol-independant
		double hardness;
		double resistance;
		enum block_bounding_box boundingBox;
		uint16_t defaultState;
		uint16_t id;
		uint16_t size;
		uint16_t materialId; // Protocol independant material id
		uint8_t stateBits; // Max state bits (between ALL protocols). 0 = no states at all
		uint8_t dropCount;
		uint8_t harvestTools
		uint8_t emitLight;
		uint8_t filterLight;
		bool diggable;
	};

	struct drop_data {
		uint16_t itemId; // Protocol independant item id
	};
]])

---Registry / tools for protocol independant block data
---@class block
local block = {}

block.blocks = {}

---@type table<integer, integer[]>
block.blockDrops = {}

---@type table<integer, integer[]>
block.harvestTools = {}

function block.loadBlocks()
end

function block.mapFallbacks()
end

function block.load()
	block.loadBlocks()
	block.mapFallbacks() -- For stuff in what we dont have data on (Like 26.3)
end

return block
