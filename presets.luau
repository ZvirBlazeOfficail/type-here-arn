local MPS = require(script.Parent.MPS)

local presets = {
	{
		game = "boom",
		path = "ReplicatedStorage.MainEvent",
		method = "FireServer",
		key = "UpdateMousePos",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
	{
		game = "ders",
		path = "ReplicatedStorage.MainRemotes.MainRemoteEvent",
		method = "FireServer",
		key = "D3RHooDMSOUEPoS233^+",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
	{
		game = "des",
		path = "ReplicatedStorage.Replicated.x43ebba2c37e.b6f61390acd4.t7b6e891cbad",
		method = "FireServer",
		key = "Y31HooDMSOUEPoS233^+",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
	{
		game = "zhd",
		path = "ReplicatedStorage.MainRemotes.MainRemoteEvent",
		method = "FireServer",
		key = "Z33H00DM2U4SEP0S^2",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
	{
		game = "zea",
		path = "ReplicatedStorage.GameRemotes.MainGameEvent",
		method = "FireServer",
		key = "Z3eHooDMSOUEPoS233^+",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
	{
		game = "glitch",
		path = "ReplicatedStorage.GameRemotes.AimPoint",
		method = "FireServer",
		key = nil,
		vectorArg = 1,
		signature = { "Vector3" },
	},
	{
		game = "dah",
		path = "ReplicatedStorage.Storage.Remotes.Unreliable",
		method = "FireServer",
		key = "UpdateMousePos",
		vectorArg = 2,
		signature = { "string", "Vector3" },
	},
}

function MPS.presets()
	return presets
end

function MPS.presetFor(key)
	if type(key) ~= "string" then
		return nil
	end
	local needle = string.lower(key)
	for _, preset in ipairs(presets) do
		if string.find(string.lower(preset.game), needle, 1, true)
			or string.find(string.lower(preset.path), needle, 1, true)
			or (preset.key and string.find(string.lower(preset.key), needle, 1, true))
		then
			return preset
		end
	end
	return nil
end

function MPS.applyPreset(preset)
	if type(preset) ~= "table" then
		return nil
	end
	local remote = MPS.findRemote(preset.path)
	if not remote then
		return nil
	end
	return {
		remote = remote,
		path = MPS.path(remote),
		method = preset.method,
		key = preset.key,
		keyOverride = true,
		vectorIndex = preset.vectorArg,
		signature = preset.signature,
		level = "PRESET",
		score = 100,
		game = preset.game,
	}
end

return MPS
