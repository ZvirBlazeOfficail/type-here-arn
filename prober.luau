local MPS = require(script.Parent.MPS)
local Scanner = require(script.Parent.scanner)

local RunService = game:GetService("RunService")

local Prober = {}

local MARKERS = {
	Vector3.new(41, 17, -29),
	Vector3.new(-58, 23, 47),
	Vector3.new(97, -31, 13),
}

Prober.spoofHook = nil
Prober.spoofed = false
Prober.mark = nil

function Prober.mount()
	if Prober.spoofHook then
		return true
	end
	local ok = pcall(function()
		local mouse = MPS.mouseOf()
		if not mouse then
			return
		end
		local prev
		prev = hookmetamethod(game, "__index", function(self, key)
			if Prober.spoofed and Prober.mark and self == mouse then
				if key == "Hit" or key == "hit" then
					local mark = Prober.mark
					return CFrame.new(mark.X, mark.Y, mark.Z)
				end
			end
			return prev(self, key)
		end, false)
		Prober.spoofHook = prev
		Prober.mouse = mouse
	end)
	return ok and Prober.spoofHook ~= nil
end

function Prober.switchSpoof(enabled, mark)
	if enabled then
		if not Prober.mount() then
			return false
		end
		Prober.mark = mark
		Prober.spoofed = true
		Scanner.spoofMark = mark
		Scanner.spoofed = true
		return true
	end
	Prober.spoofed = false
	Scanner.spoofed = false
	Scanner.spoofMark = nil
	Prober.mark = nil
	return true
end

function Prober.spoof(entry, duration)
	Scanner.start()
	entry = entry or Scanner.top()
	if not entry then
		return nil, "no cand"
	end
	local real = MPS.cursor()
	if not real then
		return nil, "mouse.Hit unavailable"
	end
	if not Prober.mount() then
		return nil, "__index hook unavailable"
	end
	local before = entry.spoofHits
	for _, offset in ipairs(MARKERS) do
		Prober.switchSpoof(true, real + offset)
		local stamp = os.clock()
		while os.clock() - stamp < (duration or 0.5) do
			RunService.Heartbeat:Wait()
		end
		Prober.switchSpoof(false)
		if entry.spoofHits > before then
			Scanner.note(entry, "mouse.Hit spoof captured")
			Scanner.recount(entry)
			return Scanner.info(entry)
		end
	end
	return nil, "spoof not observed"
end

function Prober.probe(entry)
	Scanner.start()
	entry = entry or Scanner.top()
	if not entry then
		return nil, "no cand"
	end
	local index = entry.vectorIndex or 2
	local key = entry.key
	local position = Vector3.new(917.25, 43.5, -611.75)
	local method = entry.method
	local a
	if entry.template then
		a = { n = entry.template.n }
		for i = 1, entry.template.n do
			local item = entry.template.items[i]
			if item.kind == "Vector3" then
				a[i] = position
			elseif i == 1 and key then
				a[i] = key
			else
				a[i] = item.value
			end
		end
	elseif key then
		a = { n = 2, key, position }
	else
		a = { n = 1, position }
	end
	local ok
	if method == "InvokeServer" then
		ok = pcall(function()
			entry.remote:InvokeServer(table.unpack(a, 1, a.n))
		end)
	else
		ok = pcall(function()
			entry.remote:FireServer(table.unpack(a, 1, a.n))
		end)
	end
	if ok then
		Scanner.note(entry, "probe accepted")
		Scanner.recount(entry)
	end
	return Scanner.info(entry), ok
end

function Prober.walk(duration, limit)
	Scanner.start()
	local list = Scanner.list()
	local results = {}
	local tested = 0
	for _, entry in ipairs(list) do
		if tested >= (limit or 6) then
			break
		end
		if entry.score >= 30 or MPS.nameScore(entry.name) >= 30 then
			tested += 1
			local description = Prober.probe(entry)
			if description then
				results[#results + 1] = description
			end
			if RunService and RunService.Heartbeat then
				RunService.Heartbeat:Wait()
			end
		end
	end
	return results
end

function Prober.teardown(hard)
	Prober.switchSpoof(false)
	if Prober.hookCallback then
		Prober.drop()
	end
	if hard and Prober.spoofHook then
		local ok = pcall(function()
			restorefunction(Prober.spoofHook)
		end)
		if ok then
			Prober.spoofHook = nil
		end
	end
	return true
end

function Prober.pin(entry, position)
	Scanner.start()
	entry = entry or Scanner.top()
	if not entry then
		return false, "no cand"
	end
	Scanner.hookRemote = entry.remote
	Scanner.hookIndex = entry.vectorIndex or 2
	Scanner.hookKey = entry.key
	Prober.holdPosition = position or MPS.cursor()
	Scanner.hookCallback = function()
		return Prober.holdPosition
	end
	return true
end

function Prober.drop()
	Scanner.hookCallback = nil
	Prober.holdPosition = nil
	return true
end

return Prober
