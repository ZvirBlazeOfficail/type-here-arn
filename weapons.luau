local MPS = require(script.Parent.MPS)

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local IGNORE = {
	["HumanoidRootPart"] = true, ["Torso"] = true, ["UpperTorso"] = true,
	["LowerTorso"] = true, ["Head"] = true, ["Left Arm"] = true,
	["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
	["LeftUpperArm"] = true, ["RightUpperArm"] = true,
	["LeftLowerArm"] = true, ["RightLowerArm"] = true,
	["LeftUpperLeg"] = true, ["RightUpperLeg"] = true,
	["LeftLowerLeg"] = true, ["RightLowerLeg"] = true,
	["LeftHand"] = true, ["RightHand"] = true, ["LeftFoot"] = true,
	["RightFoot"] = true, ["Humanoid"] = true, ["Animator"] = true,
	["Animate"] = true, ["Health"] = true, ["Info"] = true, ["DataFolder"] = true,
}

local NAME_PATTERN = "^%[(.+)%]$"

function MPS.stripBrackets(name)
	if type(name) ~= "string" then
		return ""
	end
	local inner = string.match(name, NAME_PATTERN)
	if inner then
		return inner
	end
	return name
end

function MPS.bagTools()
	local result = {}
	local backpack = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	if not backpack then
		return result
	end
	local ok, children = pcall(function()
		return backpack:GetChildren()
	end)
	if not ok then
		return result
	end
	for _, child in ipairs(children) do
		if MPS.toolLike(child) then
			result[#result + 1] = child
		end
	end
	return result
end

function MPS.backpack(candidates)
	local backpack = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	if not backpack or type(candidates) ~= "table" then
		return nil
	end
	local child
	for _, wanted in ipairs(candidates) do
		local ok, hit = pcall(function()
			return backpack:FindFirstChild(wanted)
		end)
		if ok then
			child = hit
		end
		if child then
			return child
		end
	end
	return nil
end

function MPS.ammo(candidates)
	local tool = MPS.backpack(candidates) or MPS.held()
	local value = MPS.stat(tool, "Ammo")
	if value ~= nil then
		return value, tool
	end
	if tool then
		local ok, children = pcall(function()
			return tool:GetChildren()
		end)
		if ok then
			for _, child in ipairs(children) do
				if string.find(string.lower(child.Name), "ammo", 1, true) then
					local read, amount = pcall(function()
						return child.Value
					end)
					if read then
						return amount, tool
					end
				end
			end
		end
	end
	return nil, tool
end

function MPS.cooldown(candidates)
	local tool = MPS.backpack(candidates) or MPS.held()
	local value = MPS.stat(tool, "ShootingCooldown")
	if value ~= nil then
		return value, tool
	end
	if tool then
		local ok, children = pcall(function()
			return tool:GetChildren()
		end)
		if ok then
			for _, child in ipairs(children) do
				local lower = string.lower(child.Name)
				if string.find(lower, "cooldown", 1, true) or string.find(lower, "firerate", 1, true) then
					local read, amount = pcall(function()
						return child.Value
					end)
					if read then
						return amount, tool
					end
				end
			end
		end
	end
	return nil, tool
end

local STAT_SUFFIX = {
	["Ammo"] = true, ["MaxAmmo"] = true, ["Clip"] = true, ["Mag"] = true,
	["ShootingCooldown"] = true, ["Cooldown"] = true, ["FireRate"] = true,
	["Damage"] = true, ["Range"] = true, ["Spread"] = true, ["Pellets"] = true,
	["ReloadTime"] = true, ["Equipped"] = true, ["IsEquipped"] = true,
	["CanShoot"] = true, ["Shooting"] = true, ["Fire"] = true, ["Heat"] = true,
}

local WEAPON_WORDS = {
	"gun", "shotgun", "revolver", "rifle", "pistol", "smg", "ak", "ar",
	"aug", "sniper", "lmg", "knife", "bat", "shovel", "sword", "hammer",
	"stop sign", "fist", "weapon", "firearm", "double barrel", "db",
}

function MPS.weaponWord(name)
	if type(name) ~= "string" then
		return false
	end
	local lower = string.lower(name)
	for _, word in ipairs(WEAPON_WORDS) do
		if string.find(lower, word, 1, true) then
			return true
		end
	end
	return false
end

function MPS.toolLike(instance)
	if not instance then
		return false
	end
	if instance.ClassName ~= "Tool" then
		return false
	end
	if IGNORE[instance.Name] then
		return false
	end
	return true
end

function MPS.stats(tool)
	local stats = {}
	if not tool then
		return stats
	end
	local ok, children = pcall(function()
		return tool:GetChildren()
	end)
	if not ok then
		return stats
	end
	for _, child in ipairs(children) do
		local className = child.ClassName
		if className == "IntValue" or className == "NumberValue" or className == "StringValue" or className == "BoolValue" then
			local readonly, value = pcall(function()
				return child.Value
			end)
			if readonly then
				stats[#stats + 1] = {
					name = child.Name,
					kind = className,
					value = value,
				}
			end
		end
	end
	return stats
end

function MPS.gunScore(tool)
	if not tool then
		return 0
	end
	local score = 0
	if MPS.weaponWord(tool.Name) then
		score += 50
	end
	for _, stat in ipairs(MPS.stats(tool)) do
		if stat.name == "Ammo" or stat.name == "ShootingCooldown" or stat.name == "Damage" then
			score += 30
		elseif STAT_SUFFIX[stat.name] then
			score += 12
		end
	end
	return score
end

function MPS.held()
	local character = LocalPlayer and LocalPlayer.Character
	if not character then
		return nil
	end
	local ok, children = pcall(function()
		return character:GetChildren()
	end)
	if not ok then
		return nil
	end
	local fallback = nil
	for _, child in ipairs(children) do
		if MPS.toolLike(child) then
			if MPS.gunScore(child) > 0 then
				return child
			end
			fallback = fallback or child
		end
	end
	return fallback
end

function MPS.bagList()
	local result = {}
	local backpack = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	if not backpack then
		return result
	end
	local ok, children = pcall(function()
		return backpack:GetChildren()
	end)
	if not ok then
		return result
	end
	for _, child in ipairs(children) do
		if MPS.toolLike(child) then
			result[#result + 1] = child
		end
	end
	return result
end

function MPS.heldLabel()
	local tool = MPS.held()
	if not tool then
		return nil
	end
	return tool.Name
end

function MPS.heldInfo()
	local tool = MPS.held()
	if not tool then
		return nil
	end
	local ammo = MPS.stat(tool, "Ammo")
	local cooldown = MPS.stat(tool, "ShootingCooldown")
	return {
		name = tool.Name,
		tool = tool,
		class = tool.ClassName,
		score = MPS.gunScore(tool),
		stats = MPS.stats(tool),
		ammo = ammo,
		cooldown = cooldown,
		gun = MPS.gunScore(tool) > 0,
	}
end

function MPS.hasGun()
	return MPS.held() ~= nil
end

local heldConnection = nil

function MPS.watchHeld(callback)
	local current = MPS.heldLabel()
	local heartbeat = game:GetService("RunService").Heartbeat
	local function check()
		local name = MPS.heldLabel()
		if name ~= current then
			current = name
			callback(name, MPS.heldInfo())
		end
	end
	if heldConnection then
		heldConnection:Disconnect()
	end
	heldConnection = heartbeat:Connect(check)
	return heldConnection
end

function MPS.unwatchHeld()
	if heldConnection then
		heldConnection:Disconnect()
		heldConnection = nil
	end
	return true
end

return MPS
