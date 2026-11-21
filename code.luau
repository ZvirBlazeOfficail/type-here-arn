local MPS = require(script.Parent.MPS)

local KEYS = {
	{
		value = 100,
		patterns = {
			"mousepos", "mousepoint", "mousehit", "aimpoint", "aimpos",
			"updatepos", "updateaim", "cursorpos", "crosshairpos", "mouseupdate",
		},
	},
	{
		value = 100,
		patterns = {
			"msouepos", "mzousepos", "mzuasepos", "mausepos", "mozepos", "msousepos", "mouusepos",
		},
	},
}

local AIM_WORDS = { "mouse", "maus", "mouz", "cursor", "aim", "cross", "reti", "look", "target" }
local POS_WORDS = { "pos", "hit", "point", "target", "look", "world" }

local function countWords(normalized, words)
	local hits, count = {}, 0
	for _, word in ipairs(words) do
		if string.find(normalized, word, 1, true) then
			count += 1
			hits[count] = word
		end
	end
	return count, hits
end

function MPS.scoreKey(text)
	local normalized = MPS.tokenize(text)
	if #normalized < 4 then
		return 0, nil
	end
	for _, group in ipairs(KEYS) do
		for _, pattern in ipairs(group.patterns) do
			if string.find(normalized, pattern, 1, true) then
				return group.value, pattern
			end
		end
	end
	if string.find(normalized, "pos", 1, true)
		and (string.find(normalized, "hoo", 1, true) or string.find(normalized, "sepo", 1, true))
	then
		return 100, "hood+mousepos"
	end
	local aim = countWords(normalized, AIM_WORDS)
	local pos = countWords(normalized, POS_WORDS)
	if aim >= 1 and pos >= 1 then
		return 85, "aim+pos"
	end
	return 0, nil
end

function MPS.scoreName(text)
	local normalized = MPS.tokenize(text)
	local aim = countWords(normalized, AIM_WORDS)
	local pos = countWords(normalized, POS_WORDS)
	if aim >= 1 and pos >= 1 then
		return 95
	end
	if aim >= 1 then
		return 65
	end
	if pos >= 1 then
		return 30
	end
	return 0
end

function MPS.isRemote(instance)
	if not instance then
		return false
	end
	local className = instance.ClassName
	return className == "RemoteEvent" or className == "RemoteFunction" or className == "UnreliableRemoteEvent"
end

function MPS.methodOf(instance)
	if instance and instance.ClassName == "RemoteFunction" then
		return "InvokeServer"
	end
	return "FireServer"
end

function MPS.signature(args, count)
	local parts = {}
	for i = 1, count do
		parts[i] = typeofSafeKind(args[i])
	end
	return parts
end

function typeofSafeKind(value)
	local kind = typeof(value)
	if kind == "Vector3" or kind == "Vector2" or kind == "CFrame" then
		return kind
	end
	if kind == "Instance" then
		return "Instance"
	end
	return kind
end

return MPS
