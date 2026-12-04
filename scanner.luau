local MPS = require(script.Parent.MPS)

local RunService = game:GetService("RunService")

local scanner = {}

local candidates = {}
local byRemote = setmetatable({}, { __mode = "k" })
local order = {}
local spy = {
	enabled = false,
	original = nil,
	subscribers = {},
}

local function note(entry, text)
	for _, existing in ipairs(entry.notes) do
		if existing == text then
			return
		end
	end
	if #entry.notes >= 8 then
		table.remove(entry.notes, 1)
	end
	entry.notes[#entry.notes + 1] = text
end

local function recompute(entry)
	local keyScore, keyText = 0, nil
	for _, record in pairs(entry.keys) do
		local value = record.score or 0
		if record.hasVector then
			value += 10
		end
		if value > keyScore then
			keyScore, keyText = value, record.key
		end
	end
	local total = math.max(entry.nameScore, keyScore)
	if entry.mouseMatches > 0 then
		total += 60 + math.min(entry.mouseMatches * 4, 20)
	end
	if entry.spoofHits > 0 then
		total += 140
	end
	if entry.times[1] and entry.times[#entry.times] then
		local span = entry.times[#entry.times] - entry.times[1]
		entry.rate = span > 0 and (#entry.times / span) or 0
	end
	if entry.vectorSeen > 0 then
		if entry.rate >= 20 then
			total += 45
		elseif entry.rate >= 8 then
			total += 10
		elseif entry.rate > 0 and entry.rate < 4 then
			total -= 20
		end
	end
	entry.score = total
	entry.key = keyText or entry.key
	return total
end

local function level(entry)
	if entry.spoofHits > 0 then
		return "CONFIRMED"
	end
	if entry.mouseMatches > 0 then
		return "MATCHED"
	end
	if entry.rate >= 12 and entry.vectorSeen > 0 then
		return "TEMPO"
	end
	if entry.score >= 40 then
		return "NAMED"
	end
	return "LOW"
end

local function register(remote, method)
	if not remote then
		return nil
	end
	local entry = byRemote[remote]
	if entry then
		return entry
	end
	local name = remote.Name
	entry = {
		remote = remote,
		name = name,
		path = MPS.path(remote),
		method = method or MPS.methodOf(remote),
		keys = {},
		seen = 0,
		vectorSeen = 0,
		vectorIndex = nil,
		mouseMatches = 0,
		spoofHits = 0,
		spoofIndex = nil,
		template = nil,
		rate = 0,
		times = {},
		nameScore = MPS.scoreName(name),
		score = MPS.scoreName(name),
		key = nil,
		notes = {},
	}
	byRemote[remote] = entry
	candidates[#candidates + 1] = entry
	order[#order + 1] = entry
	return entry
end

local function snapshot(args, count)
	local copy = { n = count, items = {} }
	for i = 1, count do
		local value = args[i]
		local kind = typeof(value)
		if kind == "Vector3" or kind == "Vector2" or kind == "CFrame" then
			copy.items[i] = { kind = kind }
		else
			copy.items[i] = { kind = kind, value = value }
		end
	end
	return copy
end

local function distance(a, b)
	if not a or not b then
		return math.huge
	end
	local ok, result = pcall(function()
		return (a - b).Magnitude
	end)
	if ok then
		return result
	end
	return math.huge
end

local function callSubscribers(remote, method, args, count)
	for _, callback in ipairs(spy.subscribers) do
		pcall(callback, remote, method, args, count)
	end
end

local function onCall(remote, method, args, count)
	if checkcaller and checkcaller() then
		return
	end
	local entry = register(remote, method)
	if count >= 1 and typeof(args[1]) == "string" then
		local key = args[1]
		local score, pattern = MPS.scoreKey(key)
		local record = entry.keys[key]
		if not record then
			record = { key = key, score = score, pattern = pattern, seen = 0 }
			entry.keys[key] = record
		end
		record.seen += 1
	end
	entry.seen += 1
	entry.method = method
	entry.times[#entry.times + 1] = os.clock()
	if #entry.times > 64 then
		table.remove(entry.times, 1)
	end
	local reference = MPS.mousePosition()
	for i = 1, count do
		local value = args[i]
		if typeof(value) == "Vector3" then
			entry.vectorSeen += 1
			if not entry.vectorIndex then
				entry.vectorIndex = i
			end
			if scanner.spoofMark and distance(value, scanner.spoofMark) <= 6 then
				entry.spoofHits += 1
				entry.spoofIndex = i
			elseif reference and distance(value, reference) <= 2.5 then
				entry.mouseMatches += 1
			end
		end
	end
	local hasVector = entry.vectorSeen > 0
	for _, record in pairs(entry.keys) do
		record.hasVector = hasVector
	end
	if entry.spoofHits > 0 or entry.mouseMatches > 0 then
		entry.template = snapshot(args, count)
	end
	recompute(entry)
	callSubscribers(remote, method, args, count)
end

scanner.spoofMark = nil
scanner.spoofed = false
scanner.subscribers = spy.subscribers

function scanner.attach()
	if spy.enabled then
		return true
	end
	local ok = pcall(function()
		local original
		original = hookmetamethod(game, "__namecall", function(self, ...)
			if not spy.enabled then
				return original(self, ...)
			end
			local method = getnamecallmethod()
			if method == "FireServer" or method == "InvokeServer" then
				if checkcaller and checkcaller() then
					return original(self, ...)
				end
				local args = table.pack(...)
				returnValue = nil
				local hookCallback = scanner.hookCallback
				if hookCallback and scanner.hookRemote == self then
					local index = scanner.hookIndex or 1
					for i = 1, args.n do
						if typeof(args[i]) == "Vector3" then
							index = i
							break
						end
					end
					local replaced = hookCallback(args[index])
					if typeof(replaced) == "Vector3" then
						args[index] = replaced
					end
					if scanner.hookKey and args.n >= 1 and typeof(args[1]) == "string" then
						args[1] = scanner.hookKey
					end
					return original(self, table.unpack(args, 1, args.n))
				end
				pcall(onCall, self, method, args, args.n)
			end
			return original(self, ...)
		end)
		spy.original = original
		spy.enabled = true
	end)
	return ok and spy.enabled
end

function scanner.detach()
	spy.enabled = false
	return true
end

function scanner.restore()
	scanner.detach()
	if not spy.original then
		return false
	end
	local ok = pcall(function()
		restorefunction(spy.original)
	end)
	if ok then
		spy.original = nil
	end
	return ok
end

function scanner.attached()
	return spy.enabled
end

function scanner.subscribe(callback)
	spy.subscribers[#spy.subscribers + 1] = callback
	return {
		Disconnect = function()
			for index, item in ipairs(spy.subscribers) do
				if item == callback then
					table.remove(spy.subscribers, index)
					return
				end
			end
		end,
	}
end

function scanner.scan()
	local remotes = MPS.listRemotes()
	for _, remote in ipairs(remotes) do
		register(remote, MPS.methodOf(remote))
	end
	return #candidates
end

function scanner.get(name)
	local needle = type(name) == "string" and string.lower(name) or nil
	for _, entry in ipairs(order) do
		if needle then
			if string.find(string.lower(entry.path), needle, 1, true) then
				return entry
			end
		else
			return entry
		end
	end
	return nil
end

function scanner.add(remote)
	if not MPS.isRemote(remote) then
		return nil
	end
	return register(remote, MPS.methodOf(remote))
end

function scanner.ranked()
	local list = {}
	for _, entry in ipairs(candidates) do
		list[#list + 1] = entry
	end
	table.sort(list, function(a, b)
		if a.score == b.score then
			return a.seen > b.seen
		end
		return a.score > b.score
	end)
	return list
end

function scanner.best()
	for _, entry in ipairs(scanner.ranked()) do
		if entry.score >= 90 and entry.template then
			return entry
		end
	end
	return scanner.ranked()[1]
end

function scanner.clear()
	for key in pairs(byRemote) do
		byRemote[key] = nil
	end
	candidates = {}
	order = {}
	return true
end

function scanner.describe(entry)
	entry = entry or scanner.best()
	if not entry then
		return nil
	end
	return {
		path = entry.path,
		method = entry.method,
		key = entry.key,
		vectorArg = entry.vectorIndex,
		signature = entry.template and MPS.signature(entry.template.items, entry.template.n) or nil,
		score = entry.score,
		level = level(entry),
		rate = entry.rate,
		seen = entry.seen,
		mouseMatches = entry.mouseMatches,
		spoofHits = entry.spoofHits,
		notes = entry.notes,
		entry = entry,
	}
end

function scanner.levelOf(entry)
	return level(entry)
end

function scanner.recompute(entry)
	return recompute(entry)
end

function scanner.note(entry, text)
	note(entry, text)
end

return scanner
