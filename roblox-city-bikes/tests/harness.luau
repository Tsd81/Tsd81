-- Loads the built place outside Studio and offers small stand-ins for Roblox services.
-- Build it first: rojo build -o WheelieOutlaws.rbxlx
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local H = { passed = 0, failed = 0, roblox = roblox }
H.place = roblox.deserializePlace(fs.readFile("WheelieOutlaws.rbxlx"))

function H.check(name, ok, detail)
	if ok then H.passed += 1 else H.failed += 1; print("FAIL  " .. name .. "  " .. tostring(detail or "")) end
end
function H.signal()
	local handlers = {}
	return {
		Connect = function(_, handler) table.insert(handlers, handler); return { Disconnect = function() local at = table.find(handlers, handler); if at then table.remove(handlers, at) end end } end,
		Once = function(self, handler) return self:Connect(handler) end,
		Wait = function() return coroutine.yield() end,
		fire = function(...) for _, handler in table.clone(handlers) do handler(...) end end,
	}
end
-- Lune hands out a new handle for the same instance, so a table finds it by comparing
local function records()
	local items, values = {}, {}
	return function(item)
		for index, other in items do
			if other == item then return values[index] end
		end
		table.insert(items, item)
		table.insert(values, {})
		return values[#values]
	end
end
local signals = records()
function H.event(item, name)
	local own = signals(item)
	own[name] = own[name] or H.signal()
	return own[name]
end
-- Properties that Lune does not keep are kept here
local kept = records()
function H.keep(class, name, default)
	roblox.implementProperty(class, name, function(item)
		local own = kept(item)
		if own[name] ~= nil then return own[name] end
		return if type(default) == "function" then default(item) else default
	end, function(item, value)
		kept(item)[name] = value
	end)
end
-- changes: [script name] = function(source) -> source
function H.environment(fakes, extra, changes)
	local place = H.place
	local gameFake = setmetatable({ JobId = "server-1" }, { __index = function(_, key)
		if key == "GetService" then
			return function(_, name) return fakes[name] or place:GetService(name) end
		elseif key == "BindToClose" then
			return function(_, handler) H.closing = handler end
		end
		return place[key]
	end })
	local loaded, run = {}, nil
	local function requireInstance(item)
		local name = item:GetFullName()
		if loaded[name] == nil then loaded[name] = run(item) end
		return loaded[name]
	end
	function run(item)
		local env = { game = gameFake, workspace = fakes.Workspace or place:GetService("Workspace"), script = item, require = requireInstance }
		for _, name in { "Instance", "Vector3", "Vector2", "CFrame", "Color3", "Enum", "UDim2", "UDim", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Region3", "PhysicalProperties", "Font", "Rect", "BrickColor" } do
			env[name] = roblox[name]
		end
		for key, value in extra do env[key] = value end
		local source = item.Source
		-- Lune keeps CFrame and Position of a part apart; Roblox does not
		source = source:gsub("(%f[%w]hull)%.Position", "%1.CFrame.Position"):gsub("(%f[%w]root)%.Position", "%1.CFrame.Position"):gsub("(%f[%w]head)%.Position", "%1.CFrame.Position")
		if changes and changes[item.Name] then source = changes[item.Name](source) end
		return luau.load(luau.compile(source), { debugName = item.Name, environment = env })()
	end
	return { require = requireInstance, run = run }
end
function H.finish()
	print(H.passed .. " checks passed, " .. H.failed .. " failed")
	require("@lune/process").exit(if H.failed > 0 then 1 else 0)
end
return H
