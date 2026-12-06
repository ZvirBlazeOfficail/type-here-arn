--!nonstrict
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

function Detect.say(text, ...)
	return log(text, ...)
end

function Detect.watchGun()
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

function Detect.onEquip(callback)
	local last = MPS.heldLabel()
	local conn = RunService.Heartbeat:Connect(function()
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
	Detect.connections[#Detect.connections + 1] = conn
	return conn
end

function Detect.awaitGun(timeout)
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
	Scanner.start()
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
	local entry = Scanner.top()
	if entry and entry.score >= 90 then
		local description = Scanner.info(entry)
		Detect.hit = description
		Detect.bindGun(description)
		log("passive match: %s", description.path)
		return description
	end
	local spoofed = Prober.spoof(entry, options.spoofTime or 0.4)
	if spoofed then
		Detect.hit = spoofed
		Detect.bindGun(spoofed)
		log("confirmed by spoof: %s", spoofed.path)
		return spoofed
	end
	local results = Prober.walk(options.sweepTime, options.sweepLimit)
	for _, description in ipairs(results) do
		if description.score >= 90 then
			Detect.hit = description
			Detect.bindGun(description)
			log("confirmed by probe: %s", description.path)
			return description
		end
	end
	log("not hit, candidates=%d", #Scanner.list())
	return nil
end

function Detect.bindGun(description)
	if not description then
		return nil
	end
	local profile = Detect.current or MPS.heldInfo()
	description.weapon = profile and profile.name or nil
	return description
end

function Detect.fire(position)
	if position == nil then
		position = MPS.cursor()
	end
	if not position then
		return false
	end
	local target = Detect.hit and Detect.hit.entry
	if not target then
		target = Scanner.top()
	end
	if not target then
		return false
	end
	local a
	if target.template then
		a = { n = target.template.n }
		for i = 1, target.template.n do
			local item = target.template.items[i]
			if item.kind == "Vector3" then
				a[i] = position
			elseif i == 1 and target.key then
				a[i] = target.key
			else
				a[i] = item.value
			end
		end
	elseif target.key then
		a = { n = 2, target.key, position }
	else
		a = { n = 1, position }
	end
	local method = target.method
	local ok
	if method == "InvokeServer" then
		ok = pcall(function()
			target.remote:InvokeServer(table.unpack(a, 1, a.n))
		end)
	else
		ok = pcall(function()
			target.remote:FireServer(table.unpack(a, 1, a.n))
		end)
	end
	return ok
end

function Detect.unplug()
	for _, conn in ipairs(Detect.connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	Detect.connections = {}
	return true
end

function Detect.dump()
	if not Detect.hit then
		return nil
	end
	return Store.dumpChannel(Detect.hit)
end

function Detect.summary()
	local description = Detect.hit or Scanner.info(Scanner.top())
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
