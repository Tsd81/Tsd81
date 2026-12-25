-- Loads the shared modules outside Roblox
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local Load = { roblox = roblox }
local done = {}
local function node(path)
	return setmetatable({ path = path }, { __index = function(self, key)
		if key == "Parent" then
			return node(string.match(self.path, "^(.*)/[^/]*$") or "")
		end
		return node((if self.path == "" then "" else self.path .. "/") .. key)
	end })
end
function Load.load(name)
	if done[name] == nil then
		local env = setmetatable({ script = node(name), require = function(item)
			return Load.load(if type(item) == "string" then string.match(item, "(%w+)$") else item.path)
		end }, { __index = function(_, key)
			return roblox[key] or getfenv()[key]
		end })
		for _, key in { "Vector3", "Vector2", "CFrame", "Color3", "Enum", "Instance" } do env[key] = roblox[key] end
		done[name] = luau.load(luau.compile(fs.readFile("src/shared/" .. name .. ".luau")), { debugName = name, environment = env })()
	end
	return done[name]
end
return Load
