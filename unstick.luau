--!nocheck
-- Снимает то, что мог навесить прошлый запуск. Ставить ничего не ставит.
-- Запускать первым, до теста. Ничего не качает: если бандл уже в памяти, зовёт его stop.

print("[fix] начинаю")

-- 1. тот же экзекутор хранит бандл в _G: забираем оттуда, если он там есть
local env = nil
pcall(function()
	if type(getgenv) == "function" then
		env = getgenv()
	end
end)
local Utils = env and rawget(env, "MPS_UTILS") or nil
if Utils == nil then
	Utils = rawget(_G, "MPS_UTILS")
end
if Utils and Utils.stop then
	pcall(function()
		if Utils.shots then
			Utils.shots.aim = nil
			Utils.shots.unseal()
		end
		Utils.stop({ hard = true })
	end)
	print("[fix] stop(hard) через живой модуль: ок")
else
	print("[fix] живой модуль не найден, снимаю напрямую")
end

-- 2. снимаем обёртки __namecall, пока они возвращаются
local dropped = 0
pcall(function()
	local meta = getrawmetatable(game)
	if not meta or not rawget(meta, "__namecall") then
		return
	end
	local current = rawget(meta, "__namecall")
	for _ = 1, 4 do
		local fine = pcall(function()
			restorefunction(current)
		end)
		if not fine then
			break
		end
		dropped = dropped + 1
		local nextHook = rawget(meta, "__namecall")
		if nextHook == current then
			break
		end
		current = nextHook
	end
end)

-- 3. проверка: обычный клик по ремоуту должен дойти
local probe, probeInfo = pcall(function()
	local found = nil
	for _, item in ipairs(game:GetDescendants()) do
		if item:IsA("RemoteEvent") and item:FindFirstAncestorOfClass("Tool") then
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
	if not found then
		return "ремоут не найден"
	end
	found:FireServer()
	return found:GetFullName()
end)

print("[fix] снято обёрток:", dropped)
print("[fix] пробный вызов:", probe, probeInfo)
print("[fix] патроны тратятся и урон идёт? значит сессия чистая")
print("[fix] нет? переподключись к серверу: хук жил в этой сессии")
