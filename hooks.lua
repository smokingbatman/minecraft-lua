---modification of hook lib for gmod
---But with quirk: only one hook!
---@class hook
local hook = {
	table = setmetatable({}, { __mode = 'k' })
}

---@param obj any
---@param func function
function hook.Add(obj, func)
	hook.table[obj] = hook.table[obj] or {}
	hook.table[obj] = func
end

function hook.Remove(obj)
	hook.table[obj] = hook.table[obj] or {}
	hook.table[obj] = nil

	if next(hook.table[obj]) == nil then
		hook.table[obj] = nil
	end
end

function hook.Run(obj, ...)
	if not hook.table[obj] then return end

	return hook.table[obj](...)
end

return hook
