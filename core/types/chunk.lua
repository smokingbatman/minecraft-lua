local ffi = require 'ffi'

---@class chunk
local chunk = {}

---From minecraft wiki
---Chunk sections store blocks, biomes and light data (both block light and sky light).
---Additionally, they can be associated with at most two local palettes—one for blocks, one for biomes.
---A chunk section can contain at maximum 4096 (16×16×16, or 212) unique block state IDs, and 64 (4×4×4) unique biome IDs
---(but, it is highly unlikely that such a section will occur in normal circumstances). 


ffi.cdef([[
	struct chunk_data {
		
	}
]])

return chunk
