--!nocheck
-- Снятие того, что могло остаться от прошлого запуска.
-- Запускать ПЕРВЫМ, до любого теста. Хуков не ставит, только убирает.

local PAT = "https://raw.githubusercontent.com/ZvirBlazeOfficail/type-here-arn/main/mps-utils.bundle.luau"

print("[fix] начинаю снятие")

-- 1. Если модуль ещё жив в этой сессии, зовём его собственный stop
local okLoad, Utils = pcall(function()
	return loadstring(game:HttpGet(PAT))()
end)
if okLoad and Utils and Utils.stop then
	pcall(function()
		Utils.shots.aim = nil
		Utils.shots.unseal()
		Utils.stop({ hard = true })
	end)
	print("[fix] stop(hard) через модуль: ок")
else
	print("[fix] модуль не загрузился, снимаю вручную")
end

-- 2. Снимаем всё, что похоже на наш __namecall, не разбираясь, чьё оно
local meta = getrawmetatable(game)
local name = "__namecall"
local dropped = 0

if meta and rawget(meta, name) then
	local current = rawget(meta, name)
	for _ = 1, 4 do
		local fine = pcall(function()
			restorefunction(current)
		end)
		if not fine then
			break
		end
		dropped = dropped + 1
		local nextHook = rawget(meta, name)
		if nextHook == current then
			break
		end
		current = nextHook
	end
end

-- 3. Проверяем, что вызовы снова проходят: шлём пустой FireServer в любой ремоут
local probeOk, probeErr = pcall(function()
	local folder = game:GetService("ReplicatedStorage")
	local found = nil
	for _, item in ipairs(folder:GetDescendants()) do
		if item:IsA("RemoteEvent") then
			found = item
			break
		end
	end
	if not found then
		for _, item in ipairs(game:GetDescendants()) do
			if item:IsA("RemoteEvent") then
				found = item
				break
			end
		end
	end
	if found then
		found:FireServer()
		return found:GetFullName()
	end
	return "ремоут не найден"
end)

print("[fix] снято обёрток:", dropped)
print("[fix] пробный вызов:", probeOk, probeErr)
print("[fix] если патроны снова тратятся и урон идёт - можно тестировать дальше")
print("[fix] если нет - переподключись к серверу, хук жил в этой сессии")
