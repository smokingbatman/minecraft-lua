local ffi = require 'ffi'

---@class dirent
---@field d_ino INT
---@field d_off INT
---@field d_reclen INT
---@field d_name STRING

---@class ffi.C
---@field opendir fun(name : STRING) : POINTER
---@field closedir fun(dirp : POINTER) : INT
---@field readdir fun(dirp : POINTER): dirent

ffi.cdef([[
	typedef struct {
	    unsigned long d_ino;
	    unsigned long d_off;
	    unsigned short d_reclen;
		unsigned char d_type;
	    char d_name[256];
	} dirent;

	typedef struct {} DIR;

	DIR *opendir(const char *name);
	int closedir(DIR *dirp);
	dirent *readdir(DIR *dirp);
]])

---@class ffi.C
local c = ffi.C

---@class mio # Minecraft IO
local mio = {}

---@param name string
function mio.openDir(name)
	local obj = c.opendir(name)

	if obj == nil then
		return error(string.format('Cant open directory %s, errno is %i', name, ffi.errno()))
	end

	return obj
end

---@param dir POINTER
function mio.closeDir(dir)
	return c.closedir(dir)
end

---@param dir POINTER
---@return dirent?
function mio.readDir(dir)
	local obj = c.readdir(dir)

	return obj
end

---@return string[]
function mio.entriesDir(dir)
	local array = {}

	local dirent = mio.readDir(dir)
	while dirent ~= nil do
		local str = ffi.string(dirent.d_name)

		if str ~= '.' and str ~= '..' then
			array[#array + 1] = str
		end

		dirent = mio.readDir(dir)
	end

	return array
end

---@param name string
function mio.entries(name)
	local dir = mio.openDir(name)

	local arr = mio.entriesDir(dir)

	mio.closeDir(dir)

	return arr
end

return mio
