-- Loads the built place outside Studio and offers small stand-ins for Roblox services.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Harness = { passed = 0, failed = 0, roblox = roblox }
Harness.place = roblox.deserializePlace(fs.readFile("KeepTheLight.rbxlx"))

function Harness.check(name, condition, detail)
	if condition then
		Harness.passed += 1
	else
		Harness.failed += 1
		print("FAIL  " .. name .. "  " .. tostring(detail or ""))
	end
end

function Harness.signal()
	local handlers = {}
	return {
		Connect = function(_, handler)
			table.insert(handlers, handler)
		end,
		fire = function(...)
			for _, handler in handlers do
				handler(...)
			end
		end,
		count = function()
			return #handlers
		end,
	}
end

-- One signal per instance and event name
local signals = {}
function Harness.event(instance, name)
	local key = instance:GetFullName() .. "|" .. name
	signals[instance] = signals[instance] or {}
	local own = signals[instance]
	own[name] = own[name] or Harness.signal()
	return own[name], key
end

function Harness.environment(fakes, extra)
	local place = Harness.place
	local gameFake = setmetatable({ JobId = "server-1" }, {
		__index = function(_, key)
			if key == "GetService" then
				return function(_, name)
					return fakes[name] or place:GetService(name)
				end
			elseif key == "BindToClose" then
				return function(_, handler)
					Harness.closing = handler
				end
			end
			return place[key]
		end,
	})
	local loaded = {}
	local run
	local function requireInstance(item)
		local name = item:GetFullName()
		if loaded[name] == nil then
			loaded[name] = run(item)
		end
		return loaded[name]
	end
	function run(item)
		local env = { game = gameFake, workspace = place:GetService("Workspace"), script = item, require = requireInstance, task = task }
		for _, name in { "Instance", "Vector3", "Vector2", "CFrame", "Color3", "Enum", "UDim2", "UDim", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Region3" } do
			env[name] = roblox[name]
		end
		for key, value in extra or {} do
			env[key] = value
		end
		local source = item.Source
		if item.Name == "Main" then
			-- Lune keeps CFrame and Position apart; Roblox does not
			source = source:gsub("%.Position(%W)", ".CFrame.Position%1")
		end
		if item.Name == "Interface" then
			source = source:gsub("local size = gui%.AbsoluteSize", "local size = Vector2.new(1280, 720)")
		end
		return luau.load(luau.compile(source), { debugName = item.Name, environment = env })()
	end
	return { require = requireInstance, run = run }
end

function Harness.finish()
	print(Harness.passed .. " checks passed, " .. Harness.failed .. " failed")
	require("@lune/process").exit(if Harness.failed > 0 then 1 else 0)
end

return Harness
