local MPS = require(script.Parent.MPS)
local Scanner = require(script.Parent.scanner)
local Weapons = require(script.Parent.weapons)

local shots = {}

local VERB = {
	shoot = true, fire = true, fireweapon = true, firegun = true,
	attack = true, hit = true, hurt = true, damage = true,
	bullet = true, pellet = true, spray = true, canshoot = true, muzzle = true,
	backdoor = true,
}

local IGNORE = {
	update = true, set = true, get = true, request = true, send = true,
	sync = true, report = true, notify = true, ping = true,
	move = true, walk = true, jump = true, sprint = true,
	chat = true, say = true, message = true, echo = true, backdoor_ = true,
}

local POINT_FIELDS = { "AimPosition", "RawAimPosition", "HitPos", "Position", "Pos", "Point" }
local PART_FIELDS = { "Instance", "HitPart", "Part", "Target" }
local AIM_LIST_FIELDS = { "Table", "List", "Shots", "Pellets" }

local function lower(text)
	if type(text) ~= "string" then
		return ""
	end
	return string.lower(text)
end

local function has(needle, hay)
	return string.find(lower(hay), needle, 1, true) ~= nil
end

local function pack(a, count)
	local out = { n = count }
	for i = 1, count do
		out[i] = a[i]
	end
	return out
end

local function pointOf(value)
	if typeof(value) ~= "Vector3" then
		return nil
	end
	return value
end

local function fieldsOf(item)
	local out = nil
	for _, name in ipairs(POINT_FIELDS) do
		if pointOf(rawget(item, name)) then
			out = out or {}
			out[#out + 1] = name
		end
	end
	return out
end

function shots.verb(name)
	local word = lower(name)
	if word == "" or IGNORE[word] then
		return 0
	end
	for verb in pairs(VERB) do
		if string.find(word, verb, 1, true) then
			return 2
		end
	end
	return 0
end

-- разбираем каждый аргумент: что в нём лежит и на что он похож
local function scanArg(value, index)
	local kind = typeof(value)
	local cell = { i = index, kind = kind }
	if kind == "string" then
		cell.text = value
		cell.word = lower(value)
		cell.verb = shots.verb(value)
		return cell
	elseif kind == "Vector3" then
		cell.point = true
		cell.value = value
		return cell
	end
	if type(value) ~= "table" then
		return cell
	end

	cell.table = true
	local keys, numeric = 0, 0
	local points, parts, aimed, listed = {}, {}, 0, 0
	local innerTable = nil
	for key, item in pairs(value) do
		keys += 1
		if type(key) == "number" then
			numeric += 1
			local itemKind = typeof(item)
			if itemKind == "Vector3" then
				cell.itemVec = true
			elseif type(item) == "table" then
				innerTable = innerTable or item
				local names = fieldsOf(item)
				if names then
					aimed += 1
					for _, name in ipairs(names) do
						points[name] = true
					end
					for _, name in ipairs(PART_FIELDS) do
						if typeof(rawget(item, name)) == "Instance" then
							parts[name] = true
						end
					end
				end
			elseif itemKind == "Instance" then
				cell.itemInst = true
			end
		elseif type(key) == "string" then
			listed += 1
		end
	end
	cell.keys = keys
	cell.numeric = numeric
	cell.pointNames = points
	cell.partNames = parts
	cell.aimed = aimed
	cell.listed = listed

	if numeric > 0 then
		cell.list = numeric
	end
	if listed > 0 and numeric == 0 then
		cell.dict = true
		if value.Table then
			cell.sub = scanArg(value.Table, 0)
			cell.tableList = cell.sub.list or 0
			cell.tableAimed = cell.sub.aimed or 0
		end
		if value.Args ~= nil then
			cell.encoded = typeof(value.Args)
		end
	end
	return cell
end

local function shapeOf(c)
	local parts = {}
	for i = 1, c.n do
		parts[i] = c.list[i].kind
	end
	return table.concat(parts, " ")
end

local function analyse(a, count)
	local c = { n = count, list = {} }
	for i = 1, count do
		c.list[i] = scanArg(a[i], i)
	end
	return c
end

function shots.score(remote, a, count)
	local c = analyse(a, count)
	local name = remote and remote.Name or ""
	local score, why = 0, {}

	local key = false
	local list = false
	local aimed = false
	local vecs = 0
	for i = 1, count do
		local cell = c.list[i]
		if cell.verb and cell.verb > 0 then
			key = true
		end
		if cell.list and cell.list > 0 then
			list = true
			if cell.aimed > 0 then
				aimed = true
			end
		end
		if cell.tableList and cell.tableList > 0 then
			list = true
			if cell.tableAimed > 0 then
				aimed = true
			end
		end
		if cell.point then
			vecs += 1
		end
	end

	if key then
		score += 70
		why[#why + 1] = "key"
	end
	if list then
		score += 60
		why[#why + 1] = "list"
	end
	if aimed then
		score += 40
		why[#why + 1] = "pellet"
	end
	if shots.verb(name) > 0 then
		score += 40
		why[#why + 1] = "name"
	end
	if has("gun", name) or has("shoot", name) or has("weapon", name) then
		score += 20
		why[#why + 1] = "gunname"
	end
	if vecs >= 2 then
		score += 20
		why[#why + 1] = "vec2"
	end
	return score, table.concat(why, ","), shapeOf(c), c
end

shots.records = {}
shots.best = nil

local function record(remote, a, count)
	local score, why, shape, c = shots.score(remote, a, count)
	local entry = shots.records[remote]
	if not entry then
		entry = { remote = remote, path = MPS.path(remote), seen = 0, best = 0, shapes = {} }
		shots.records[remote] = entry
	end
	entry.seen += 1
	entry.last = os.clock()
	entry.shape = shape
	entry.shapes[shape] = (entry.shapes[shape] or 0) + 1
	if score >= entry.best then
		entry.best = score
		entry.why = why
		entry.sample = pack(a, count)
		entry.cells = c
	end
	if not shots.best or score > (shots.best.best or 0) then
		shots.best = entry
	end
	return entry
end

function shots.list()
	local out = {}
	for _, entry in pairs(shots.records) do
		out[#out + 1] = entry
	end
	table.sort(out, function(left, right)
		if left.best ~= right.best then
			return left.best > right.best
		end
		return left.path < right.path
	end)
	return out
end

function shots.top()
	return shots.list()[1]
end

function shots.wipe()
	shots.records = {}
	shots.best = nil
	shots.pending = {}
	return true
end

shots.pending = {}

function shots.fire()
	shots.pending[#shots.pending + 1] = os.clock()
	if #shots.pending > 8 then
		table.remove(shots.pending, 1)
	end
	return true
end

function shots.armed(seconds)
	local window = seconds or 0.35
	local now = os.clock()
	while shots.pending[1] and now - shots.pending[1] > window do
		table.remove(shots.pending, 1)
	end
	return #shots.pending > 0
end

-- нормаль/ось: 0 или 1 в компонентах, длина около единицы
local function axis(point)
	local x, y, z = math.abs(point.X), math.abs(point.Y), math.abs(point.Z)
	local unit = (x == 1 and y == 0 and z == 0)
		or (x == 0 and y == 1 and z == 0)
		or (x == 0 and y == 0 and z == 1)
	return unit
end

-- какой аргумент несёт точку прицела
function shots.marker(entry)
	local c = entry and entry.cells
	if not c then
		return nil
	end
	local bestList, bestSize = nil, 0
	for i = 1, c.n do
		local cell = c.list[i]
		if cell.list and cell.list > 0 and (cell.aimed or 0) > 0 and cell.list > bestSize then
			bestList, bestSize = i, cell.list
		end
	end
	if bestList then
		return { index = bestList, kind = "list", cell = c.list[bestList] }
	end
	local bestVec = nil
	for i = 1, c.n do
		local cell = c.list[i]
		if cell.point and not axis(cell.value) then
			bestVec = i
		end
	end
	local triple = nil
	for i = 1, c.n - 2 do
		if c.list[i].kind == "number" and c.list[i + 1].kind == "number" and c.list[i + 2].kind == "number" then
			triple = i
			break
		end
	end
	if triple then
		return { index = triple, kind = "numbers", cell = c.list[triple] }
	end
	if bestVec then
		return { index = bestVec, kind = "vector", cell = c.list[bestVec] }
	end
	for i = 1, c.n do
		local cell = c.list[i]
		if cell.tableList and cell.tableList > 0 then
			return { index = i, kind = "table", cell = cell, inner = "Table" }
		end
	end
	return nil
end

local function setPoints(item, point, keep, center)
	for _, name in ipairs(POINT_FIELDS) do
		local value = rawget(item, name)
		if typeof(value) == "Vector3" then
			local target = point
			if keep then
				target = point + (value - center)
			end
			rawset(item, name, target)
		end
	end
end

function shots.spread(a, index)
	local list = a[index]
	if type(list) ~= "table" then
		list = type(list) == "table" and list.Table
	end
	if type(list) ~= "table" then
		return 0, Vector3.new()
	end
	local total, sum = 0, Vector3.new()
	for j = 1, #list do
		local item = list[j]
		if type(item) == "table" then
			for _, name in ipairs(POINT_FIELDS) do
				local value = rawget(item, name)
				if typeof(value) == "Vector3" then
					sum += value
					total += 1
					break
				end
			end
		elseif typeof(item) == "Vector3" then
			sum += item
			total += 1
		end
	end
	if total == 0 then
		return 0, Vector3.new()
	end
	return total, Vector3.new(sum.X / total, sum.Y / total, sum.Z / total)
end

function shots.redirect(a, marker, target, keepSpread)
	if not marker or typeof(target) ~= "Vector3" then
		return false
	end
	local index = marker.index
	if marker.kind == "vector" then
		a[index] = target
		return true
	end
	if marker.kind == "numbers" then
		a[index], a[index + 1], a[index + 2] = target.X, target.Y, target.Z
		return true
	end
	local list = a[index]
	if marker.kind == "table" and type(list) == "table" then
		list = list[marker.inner or "Table"]
	end
	if type(list) ~= "table" then
		return false
	end
	local keep = keepSpread == true
	local center = Vector3.new()
	if keep then
		local total, mid = shots.spread(a, index)
		center = mid
		if total == 0 then
			keep = false
		end
	end
	for j = 1, #list do
		local item = list[j]
		if type(item) == "table" then
			for _, name in ipairs(POINT_FIELDS) do
				local value = rawget(item, name)
				if typeof(value) == "Vector3" then
					rawset(item, name, keep and (target + (value - center)) or target)
				end
			end
		elseif typeof(item) == "Vector3" then
			list[j] = target
		end
	end
	return true
end

-- точки в списке: первая обычно ствол, вторая — куда попали
local function pointSlots(list)
	local out = {}
	for i = 1, #list do
		local value = list[i]
		if typeof(value) == "Vector3" and not axis(value) then
			out[#out + 1] = i
		end
	end
	return out
end

local function hitSlot(list)
	local slots = pointSlots(list)
	if #slots >= 2 then
		return slots[2]
	end
	return slots[1]
end

-- подпись получает либо таблицу аргументов, либо пакет с ней внутри
local function targetList(packed)
	if packed.n == 1 and type(packed[1]) == "table" then
		local inner = packed[1]
		if inner.Table then
			return inner.Table
		end
		return inner
	end
	return packed
end

local function findSignature()
	local scripts = nil
	local ok = pcall(function()
		scripts = getinstances and getinstances() or nil
	end)
	if not scripts then
		pcall(function()
			scripts = getscripts and getscripts() or nil
		end)
	end
	if not scripts then
		return nil
	end
	local seen, hits = {}, {}
	for _, item in ipairs(scripts) do
		local name = lower(item.Name)
		if string.find(name, "signature", 1, true) or string.find(name, "shotsig", 1, true) then
			if not seen[item] then
				seen[item] = true
				hits[#hits + 1] = item
			end
		end
	end
	for _, item in ipairs(hits) do
		local got, result = pcall(function()
			return require(item)
		end)
		if got and type(result) == "function" then
			return item, result
		end
	end
	return nil
end

-- игры, которые подписывают вызов: подменяем точку до того, как посчитан хеш
function shots.seal(options)
	options = options or {}
	if shots.sealed then
		return shots.sealed
	end
	local module, fn = findSignature()
	if not fn then
		return nil
	end
	local wrapper = nil
	local backed = fn
	wrapper = function(...)
		local a = table.pack(...)
		if shots.aim then
			local list = targetList(a)
			local index = hitSlot(list)
			if index then
				local target = shots.aim(nil, list, #list)
				if typeof(target) == "Vector3" then
					list[index] = target
				end
			end
		end
		return backed(table.unpack(a, 1, a.n))
	end
	local done = pcall(function()
		hookfunction(fn, wrapper)
	end)
	if not done then
		return nil
	end
	shots.sealed = { module = module, original = fn, wrapper = wrapper }
	return shots.sealed
end

function shots.unseal()
	if not shots.sealed then
		return false
	end
	pcall(function()
		restorefunction(shots.sealed.original)
	end)
	shots.sealed = nil
	return true
end

shots.aim = nil



function shots.apply(remote, a, count)
	if not shots.aim then
		return false
	end
	local entry = shots.records[remote] or shots.best
	local marker = shots.marker(entry)
	if not marker then
		return false
	end
	local target = shots.aim(remote, a, count, entry)
	if typeof(target) ~= "Vector3" then
		return false
	end
	return shots.redirect(a, marker, target, shots.keepSpread)
end

function shots.auto(options)
	options = options or {}
	shots.keepSpread = options.spread ~= false
	if shots.token then
		return shots.token
	end
	shots.token = Scanner.subscribe(function(remote, method, a, count)
		if method ~= "FireServer" and method ~= "InvokeServer" then
			return
		end
		local entry = record(remote, a, count)
		if shots.sealed then
			return
		end
		if shots.aim and (entry.best or 0) >= 60 then
			shots.apply(remote, a, count)
		end
	end)
	return shots.token
end

function shots.report()
	local lines = {}
	for _, entry in ipairs(shots.list()) do
		local marker = shots.marker(entry)
		lines[#lines + 1] = string.format("%-50s %3d  %-24s %s%s",
			entry.path, entry.best or 0, entry.why or "-", entry.shape or "-",
			marker and ("  aim[" .. marker.index .. ":" .. marker.kind .. "]") or "")
	end
	if #lines == 0 then
		return "no calls seen yet"
	end
	return table.concat(lines, "\n")
end

return shots
