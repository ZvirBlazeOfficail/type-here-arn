--!nocheck
-- Снятие того, что мог навесить прошлый запуск. Ставить ничего не ставит,
-- ничего не качает: если бандл ещё жив в памяти, зовёт его собственный stop.
-- Запускать первым, до любого теста.

print("[fix] начинаю")

-- 1. ищем живой модуль: сначала окружение экзекутора, потом _G
local Utils = nil
pcall(function()
	if type(getgenv) == "function" then
		local env = getgenv()
		if type(env) == "table" then
			Utils = rawget(env, "MPS_UTILS")
		end
	end
end)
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
local pcallOk, pcallErr = pcall(function()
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
if not pcallOk then
	print("[fix] getrawmetatable/restorefunction не сработали:", pcallErr)
end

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
print("[fix] патроны тратятся и урон идёт? сессия чистая, можно тестировать")
print("[fix] нет? переподключись к серверу: хук жил в этой сессии")
