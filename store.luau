local MPS = require(script.Parent.MPS)

local FILE = "mps_profile.json"

function MPS.storeProfile(profile)
	if type(profile) ~= "table" then
		return false
	end
	local encoded = MPS.jsonEncode(profile)
	if not encoded then
		return false
	end
	return MPS.writeFile(FILE, encoded)
end

function MPS.readProfile()
	local raw = MPS.readFile(FILE)
	if not raw then
		return nil
	end
	local decoded = MPS.jsonDecode(raw)
	if type(decoded) ~= "table" then
		return nil
	end
	return decoded
end

function MPS.exportChannel(channel)
	if type(channel) ~= "table" or type(channel.path) ~= "string" then
		return nil
	end
	local payload = {
		path = channel.path,
		method = channel.method,
		key = channel.key,
		vectorArg = channel.vectorArg,
		signature = channel.signature,
		score = channel.score,
		level = channel.level,
		weapon = channel.weapon,
	}
	local encoded = MPS.jsonEncode(payload)
	if not encoded then
		return nil
	end
	local safe = string.gsub(string.lower(channel.path), "[^%w]", "_")
	local name = "mousepos_" .. string.sub(safe, 1, 48) .. ".json"
	MPS.writeFile(name, encoded)
	MPS.copy(channel.path)
	return name
end

return MPS
