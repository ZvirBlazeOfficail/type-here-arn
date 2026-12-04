local MPS = require(script.Parent.MPS)
local Scanner = require(script.Parent.scanner)
local Prober = require(script.Parent.prober)
local Store = require(script.Parent.store)

local RunService = game:GetService("RunService")

local Detect = {}

Detect.history = {}
Detect.current = nil
Detect.onFound = nil

local function log(text, ...)
	local line = text
	if select("#", ...) > 0 then
		line = string.format(text, ...)
	end
	Detect.history[#Detect.history + 1] = line
	if Detect.verbose then
		print("[mps] " .. line)
	end
	return line
end

function Detect.log(text, ...)
	return log(text, ...)
end

function Detect.trackWeapon()
	local profile = MPS.heldInfo()
	Detect.current = profile
	if profile then
		log("held: %s ammo=%s cooldown=%s", profile.name, tostring(profile.ammo), tostring(profile.cooldown))
	else
		log("held: none")
	end
	return profile
end

Detect.connections = {}

function Detect.weaponEquipHook(callback)
	local last = MPS.heldLabel()
	local connection = RunService.Heartbeat:Connect(function()
		local name = MPS.heldLabel()
		if name ~= last then
			last = name
			local profile = MPS.heldInfo()
			Detect.current = profile
			log("weapon changed: %s", tostring(name))
			if callback then
				callback(profile)
			end
		end
	end)
	Detect.connections[#Detect.connections + 1] = connection
	return connection
end

function Detect.waitForWeapon(timeout)
	local deadline = os.clock() + (timeout or 15)
	while os.clock() < deadline do
		local profile = MPS.heldInfo()
		if profile then
			Detect.current = profile
			return profile
		end
		RunService.Heartbeat:Wait()
	end
	return nil
end

function Detect.find(options)
	options = options or {}
	Scanner.attach()
	Scanner.scan()
	local profile = MPS.heldInfo()
	Detect.current = profile
	if profile then
		log("hunting with %s", profile.name)
	else
		log("hunting without weapon")
	end
	local seconds = options.listen or 3
	local stamp = os.clock()
	while os.clock() - stamp < seconds do
		RunService.Heartbeat:Wait()
	end
	local entry = Scanner.best()
	if entry and entry.score >= 90 then
		local description = Scanner.describe(entry)
		Detect.found = description
		Detect.attachWeapon(description)
		log("passive match: %s", description.path)
		return description
	end
	local spoofed = Prober.spoof(entry, options.spoofTime or 0.4)
	if spoofed then
		Detect.found = spoofed
		Detect.attachWeapon(spoofed)
		log("confirmed by spoof: %s", spoofed.path)
		return spoofed
	end
	local results = Prober.sweep(options.sweepTime, options.sweepLimit)
	for _, description in ipairs(results) do
		if description.score >= 90 then
			Detect.found = description
			Detect.attachWeapon(description)
			log("confirmed by probe: %s", description.path)
			return description
		end
	end
	log("not found, candidates=%d", #Scanner.ranked())
	return nil
end

function Detect.attachWeapon(description)
	if not description then
		return nil
	end
	local profile = Detect.current or MPS.heldInfo()
	description.weapon = profile and profile.name or nil
	return description
end

function Detect.send(position)
	if position == nil then
		position = MPS.mousePosition()
	end
	if not position then
		return false
	end
	local target = Detect.found and Detect.found.entry
	if not target then
		target = Scanner.best()
	end
	if not target then
		return false
	end
	local args
	if target.template then
		args = { n = target.template.n }
		for i = 1, target.template.n do
			local item = target.template.items[i]
			if item.kind == "Vector3" then
				args[i] = position
			elseif i == 1 and target.key then
				args[i] = target.key
			else
				args[i] = item.value
			end
		end
	elseif target.key then
		args = { n = 2, target.key, position }
	else
		args = { n = 1, position }
	end
	local method = target.method
	local ok
	if method == "InvokeServer" then
		ok = pcall(function()
			target.remote:InvokeServer(table.unpack(args, 1, args.n))
		end)
	else
		ok = pcall(function()
			target.remote:FireServer(table.unpack(args, 1, args.n))
		end)
	end
	return ok
end

function Detect.unplug()
	for _, connection in ipairs(Detect.connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	Detect.connections = {}
	return true
end

function Detect.dump()
	if not Detect.found then
		return nil
	end
	return Store.exportChannel(Detect.found)
end

function Detect.summary()
	local description = Detect.found or Scanner.describe(Scanner.best())
	if not description then
		return "no channel"
	end
	return table.concat({
		("channel: %s"):format(description.path),
		("method: %s"):format(description.method),
		("key: %s"):format(tostring(description.key)),
		("vector arg: %s"):format(tostring(description.vectorArg)),
		("level: %s score: %d"):format(description.level, description.score),
		("weapon: %s"):format(tostring(description.weapon)),
	}, "\n")
end

return Detect
