local Utils = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/mps-utils/init.luau"))()

Utils.start({ verbose = true })

local weapon = Utils.heldInfo()

print(Utils.detect.report())

Utils.detect.onFound = function(channel)
	print("channel:", channel.path, channel.method, channel.key, channel.vectorArg)
end

Utils.hold = function(position)
	return Utils.detect.send(position)
end
