--!nocheck
-- обёртка над вызовами remote через __namecall: замечает исходящие вызовы и даёт их поправить

local MPS = require(script.Parent.MPS)

local RunService = game:GetService("RunService")

local scanner = {}

local candidates = {}
local byRemote = setmetatable({}, { __mode = "k" })
local order = {}
local spy = {
	enabled = false,
	prev = nil,
	listeners = {},
}

-- то, что вернул hookmetamethod: снимать надо именно это, а не тот, кто вызвал первым
local hookTarget = nil
local hookedYet = false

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

local function recount(entry)
	local keyScore, keyText = 0, nil
	for _, record in pairs(entry.keys) do
		local value = record.score or 0
		if record.vecd then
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
		method = method or MPS.method(remote),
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
		nameScore = MPS.nameScore(name),
		score = MPS.nameScore(name),
		key = nil,
		notes = {},
	}
	byRemote[remote] = entry
	candidates[#candidates + 1] = entry
	order[#order + 1] = entry
	return entry
end

local function freeze(a, count)
	local copy = { n = count, items = {} }
	for i = 1, count do
		local value = a[i]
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

local function callSubscribers(remote, method, a, count)
	for _, callback in ipairs(spy.listeners) do
		pcall(callback, remote, method, a, count)
	end
end

local function onCall(remote, method, a, count)
	if checkcaller and checkcaller() then
		return
	end
	local entry = register(remote, method)
	if count >= 1 and typeof(a[1]) == "string" then
		local key = a[1]
		local score, pattern = MPS.keyScore(key)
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
	local reference = MPS.cursor()
	for i = 1, count do
		local value = a[i]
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
	local vecd = entry.vectorSeen > 0
	for _, record in pairs(entry.keys) do
		record.vecd = vecd
	end
	if entry.spoofHits > 0 or entry.mouseMatches > 0 then
		entry.template = freeze(a, count)
	end
	recount(entry)
	callSubscribers(remote, method, a, count)
end

scanner.spoofMark = nil
scanner.spoofed = false
scanner.listeners = spy.listeners

function scanner.start()
	if hookedYet then
		spy.enabled = true
		return true
	end
	local ok = pcall(function()
		local prev
		local function watch(self, ...)
			-- тело в pcall: упавший хук не должен ронять вызов игры,
			-- иначе перестают уходить патроны и клики
			local args = table.pack(...)
			local patched = false
			local fine, err = pcall(function()
				if not spy.enabled then
					return
				end
				local method = getnamecallmethod()
				if method ~= "FireServer" and method ~= "InvokeServer" then
					return
				end
				if checkcaller and checkcaller() then
					return
				end
				returnValue = nil
				local hookCallback = scanner.hookCallback
				if hookCallback and scanner.hookRemote == self then
					patched = true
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
				else
					pcall(onCall, self, method, args, args.n)
				end
			end)
			if not fine then
				scanner.lastError = err
			end
			if patched then
				return prev(self, table.unpack(args, 1, args.n))
			end
			return prev(self, ...)
		end
		hookTarget = hookmetamethod(game, "__namecall", watch)
		prev = hookTarget
		spy.prev = prev
		hookedYet = true
		spy.enabled = true
	end)
	return ok and spy.enabled
end

function scanner.mute()
	spy.enabled = false
	return true
end

function scanner.unhook()
	scanner.mute()
	if not hookTarget then
		return false
	end
	local ok = pcall(function()
		restorefunction(hookTarget)
	end)
	if ok then
		hookTarget = nil
		spy.prev = nil
		hookedYet = false
	end
	return ok
end

function scanner.hooked()
	return spy.enabled
end

function scanner.subscribe(callback)
	spy.listeners[#spy.listeners + 1] = callback
	return {
		Disconnect = function()
			for index, item in ipairs(spy.listeners) do
				if item == callback then
					table.remove(spy.listeners, index)
					return
				end
			end
		end,
	}
end

function scanner.scan()
	local remotes = MPS.remoteList()
	for _, remote in ipairs(remotes) do
		register(remote, MPS.method(remote))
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
	if not MPS.remoteLike(remote) then
		return nil
	end
	return register(remote, MPS.method(remote))
end

function scanner.list()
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

function scanner.top()
	for _, entry in ipairs(scanner.list()) do
		if entry.score >= 90 and entry.template then
			return entry
		end
	end
	return scanner.list()[1]
end

function scanner.wipe()
	for key in pairs(byRemote) do
		byRemote[key] = nil
	end
	candidates = {}
	order = {}
	return true
end

function scanner.info(entry)
	entry = entry or scanner.top()
	if not entry then
		return nil
	end
	return {
		path = entry.path,
		method = entry.method,
		key = entry.key,
		vectorArg = entry.vectorIndex,
		shape = entry.template and MPS.shape(entry.template.items, entry.template.n) or nil,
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

function scanner.level(entry)
	return level(entry)
end

function scanner.recount(entry)
	return recount(entry)
end

function scanner.note(entry, text)
	note(entry, text)
end

return scanner
