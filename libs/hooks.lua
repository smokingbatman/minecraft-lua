---modification of hook lib for gmod
---But with quirk: only one hook!
---@class hook
local hook = {
	table = setmetatable({}, { __mode = 'k' }),
	tables = setmetatable({}, { __mode = 'k' })
}

---@param obj any
---@param strOrFunc string
---@param func function
---@overload fun(obj : any, strOrFunc : function)
function hook.Add(obj, strOrFunc, func)
	if func then
		hook.tables[obj] = hook.tables[obj] or {}
		hook.tables[obj][strOrFunc] = func
	else
		hook.table[obj] = strOrFunc
	end
end

function hook.Remove(obj, str)
	if str then
		hook.tables[obj] = hook.tables[obj] or {}
		hook.tables[obj][str] = nil

		if next(hook.table[obj]) == nil then
			hook.table[obj] = nil
		end
	else
		hook.table[obj] = nil
	end
end

function hook.Run(obj, ...)
	if not hook.table[obj] then return end

	return hook.table[obj](...)
end

function hook.RunMultiple(obj, ...)
	if not hook.tables[obj] then return end

	for k, v in pairs(hook.tables[obj]) do
		local a, b, c, d = v(...)

		if a ~= nil then
			return a, b, c, d
		end
	end
end

function hook.RunNamed(obj, str, ...)
	if not hook.tables[obj] then return end
	if not hook.tables[obj][str] then return end

	return hook.tables[obj][str](...)
end

return hook
