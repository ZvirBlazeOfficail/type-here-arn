--!nocheck
-- Минимальная проверка: не вешает ли сборка локальные вызовы.
-- Ничего не подменяет. Запускать первым. Если после него патроны тратятся,
-- урон идёт, а AFK снимается - сборка чистая, можно гонять test-dah.

local BUNDLE = "https://raw.githubusercontent.com/ZvirBlazeOfficail/type-here-arn/main/mps-utils.bundle.luau"

print("[smoke] старт")

local ok, Utils = pcall(function()
	return loadstring(game:HttpGet(BUNDLE))()
end)
if not ok then
	warn("[smoke] бандл не загрузился:", Utils)
	return
end
print("[smoke] бандл в памяти, хуков нет:", Utils.running() == false)

-- 1. смотрим, что вообще проходит через __namecall в этой игре
local seen, methods = 0, {}
local meta = getrawmetatable(game)
local prevNamecall = meta and rawget(meta, "__namecall")

if prevNamecall then
	hookmetamethod(game, "__namecall", function(self, ...)
		seen = seen + 1
		local fine, method = pcall(getnamecallmethod)
		if fine then
			methods[tostring(method)] = (methods[tostring(method)] or 0) + 1
		end
		return prevNamecall(self, ...)
	end)
end

-- 2. ставим наш хук и смотрим, доходят ли вызовы
Utils.start({})
print("[smoke] наш хук стоит:", Utils.running())

task.wait(6)
print("[smoke] вызовов через __namecall:", seen)
local list = {}
for name, count in pairs(methods) do
	list[#list + 1] = name .. "=" .. count
end
table.sort(list)
print("[smoke] методы:", table.concat(list, " "))
print("[smoke] ошибка нашего хука:", tostring(Utils.scanner.lastError))
print("[smoke] вызовов выстрела увидели:", #Utils.shots.list())

-- 3. снимаем и проверяем, что вызовы идут после снятия
Utils.stop({ hard = true })
print("[smoke] после stop(hard) наш хук снят:", Utils.running() == false)

table.clear(methods)
seen = 0
task.wait(4)
print("[smoke] после снятия вызовов:", seen, "методы:", table.concat((function()
	local out = {}
	for name, count in pairs(methods) do
		out[#out + 1] = name .. "=" .. count
	end
	return out
end)(), " "))

-- 4. снимаем свой наблюдательный хук
if prevNamecall then
	pcall(function()
		restorefunction(prevNamecall)
	end)
end

print("[smoke] готово. ВАЖНО: между шагами постреляй руками и напиши,")
print("[smoke] тратятся ли патроны на шаге 2 и на шаге 3")
