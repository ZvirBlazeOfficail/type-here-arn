--!nocheck
local Utils = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/mps-utils/init.luau"))()

Utils.start({ verbose = true })

local weapon = Utils.heldInfo()

print(Utils.detect.summary())

Utils.detect.onFound = function(channel)
	print("channel:", channel.path, channel.method, channel.key, channel.vectorArg)
end

Utils.hold = function(position)
	return Utils.detect.fire(position)
end

-- игры, где точка уезжает вместе с подписью, перехватываем на шаг раньше:
-- shot(P) — твоя точка, подпись считается уже по ней
local point = Vector3.new(0, 0, 0)
Utils.shots.aim = function()
	return point
end
Utils.shots.seal()

print(Utils.shots.report())
