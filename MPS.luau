local MPS = {}

MPS.version = "1.0.0"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

function MPS.stat(tool, name)
	if not tool or type(name) ~= "string" then
		return nil
	end
	local child
	local ok, found = pcall(function()
		return tool:FindFirstChild(name)
	end)
	if ok then
		child = found
	end
	if not child then
		return nil
	end
	local valueOk, value = pcall(function()
		return child.Value
	end)
	if valueOk then
		return value, child
	end
	return nil, child
end

function MPS.armed(profile)
	if not profile then
		return false
	end
	if profile.ammo ~= nil and profile.ammo <= 0 then
		return false
	end
	return true
end

function MPS.holdTime(profile)
	if not profile or not profile.cooldown then
		return nil
	end
	local value = profile.cooldown
	if type(value) == "number" and value > 0 then
		return value
	end
	return nil
end

local function typeofSafe(value)
	if typeof then
		local ok, result = pcall(typeof, value)
		if ok then
			return result
		end
	end
	return type(value)
end

local LEET = {
	["0"] = "o", ["1"] = "i", ["2"] = "z", ["3"] = "e", ["4"] = "a", ["5"] = "s",
	["6"] = "g", ["7"] = "t", ["8"] = "b", ["9"] = "g", ["@"] = "a", ["$"] = "s",
	["!"] = "i", ["|"] = "l", ["+"] = "t",
}

function MPS.tokenize(text)
	if type(text) ~= "string" or text == "" then
		return ""
	end
	local lower = string.lower(text)
	local letters, count = {}, 0
	for i = 1, #lower do
		local char = string.sub(lower, i, i)
		char = LEET[char] or char
		local code = string.byte(char)
		if code and code >= 97 and code <= 122 then
			count += 1
			letters[count] = char
		end
	end
	return table.concat(letters, "", 1, count)
end

function MPS.path(instance)
	if not instance then
		return ""
	end
	local parts, guard = {}, 0
	local cursor = instance
	while cursor and cursor ~= game and guard < 64 do
		guard += 1
		local name = cursor.Name
		table.insert(parts, 1, name)
		cursor = cursor.Parent
	end
	if #parts == 0 then
		return ""
	end
	return table.concat(parts, ".")
end

function MPS.findRemote(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local needle = string.lower(name)
	local stack = { ReplicatedStorage, game:GetService("ReplicatedFirst") }
	local visited = 0
	while #stack > 0 do
		local current = table.remove(stack)
		if current then
			visited += 1
			if visited > 40000 then
				break
			end
			local ok, children = pcall(function()
				return current:GetChildren()
			end)
			if ok then
				for _, child in ipairs(children) do
					local className = child.ClassName
					if className == "RemoteEvent" or className == "RemoteFunction" or className == "UnreliableRemoteEvent" then
						if string.lower(child.Name) == needle or string.find(string.lower(MPS.path(child)), needle, 1, true) then
							return child, MPS.path(child)
						end
					end
					table.insert(stack, child)
				end
			end
		end
	end
	return nil
end

function MPS.listRemotes()
	local result = {}
	local stack = { ReplicatedStorage, game:GetService("ReplicatedFirst") }
	local visited = 0
	while #stack > 0 do
		local current = table.remove(stack)
		if current then
			visited += 1
			if visited > 40000 then
				break
			end
			local ok, children = pcall(function()
				return current:GetChildren()
			end)
			if ok then
				for _, child in ipairs(children) do
					local className = child.ClassName
					if className == "RemoteEvent" or className == "RemoteFunction" or className == "UnreliableRemoteEvent" then
						result[#result + 1] = child
					end
					table.insert(stack, child)
				end
			end
		end
	end
	return result
end

function MPS.getMouse()
	if not LocalPlayer then
		return nil
	end
	local ok, mouse = pcall(function()
		return LocalPlayer:GetMouse()
	end)
	if ok then
		return mouse
	end
	return nil
end

function MPS.mousePosition()
	local mouse = MPS.getMouse()
	if not mouse then
		return nil
	end
	local ok, position = pcall(function()
		return mouse.Hit.Position
	end)
	if ok then
		return position
	end
	return nil
end

function MPS.readFile(name)
	if type(name) ~= "string" then
		return nil
	end
	local ok, content = pcall(function()
		return readfile(name)
	end)
	if ok then
		return content
	end
	return nil
end

function MPS.writeFile(name, content)
	if type(name) ~= "string" or type(content) ~= "string" then
		return false
	end
	local ok = pcall(function()
		writefile(name, content)
	end)
	return ok
end

function MPS.copy(text)
	if type(text) ~= "string" then
		return false
	end
	local ok = pcall(function()
		setclipboard(text)
	end)
	return ok
end

function MPS.jsonEncode(value)
	local ok, encoded = pcall(function()
		return game:GetService("HttpService"):JSONEncode(value)
	end)
	if ok then
		return encoded
	end
	return nil
end

function MPS.jsonDecode(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return game:GetService("HttpService"):JSONDecode(text)
	end)
	if ok then
		return decoded
	end
	return nil
end

return MPS
