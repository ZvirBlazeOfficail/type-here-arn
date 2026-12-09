--!nocheck
-- Проверка shots на Dah Aim Trainer (и на любой другой hood, где точка подписана).
-- Порядок: подключение -> ловим вызов -> подмена без подписи -> подмена через подпись -> снятие.
--
-- ВАЖНО: скрипт НИЧЕГО не подменяет, пока ты не вызовешь Utils.shots.aim.
-- Между шагами стреляй сам, руками: скрипт не нажимает за тебя.

local BUNDLE = "https://raw.githubusercontent.com/ZvirBlazeOfficail/type-here-arn/main/mps-utils.bundle.luau"

-- сначала снимаем всё, что могло остаться от прошлого запуска
loadstring(game:HttpGet("https://raw.githubusercontent.com/ZvirBlazeOfficail/type-here-arn/main/unstick.luau"))()

local ok, Utils = pcall(function()
	return loadstring(game:HttpGet(BUNDLE))()
end)
if not ok then
	warn("[test] бандл не загрузился:", Utils)
	return
end
print("[test] бандл загружен, хуков не стоит:", Utils.running() == false)

local POINT = Vector3.new(0, 50, 0) -- сюда будем уводить дробь, правь под свою карту
local REPORT_EVERY = 0.5          -- как часто печатать найденные вызовы, сек

Utils.start({})
print("[test] start() ок, жду вызовы выстрела")

-- ── шаг 1: ловим форму вызова ───────────────────────────────────────────────
local printed = 0
local watcher = task.spawn(function()
	while true do
		local list = Utils.shots.list()
		if #list > printed then
			for i = printed + 1, #list do
				local entry = list[i]
				local mark = Utils.shots.marker(entry)
				print(string.format("[test] вызов: %s", entry.path))
				print(string.format("        очки=%d форма=%s", entry.best or 0, entry.shape or "-"))
				print(string.format("        точка: %s", mark and ("аргумент " .. mark.index .. ", " .. mark.kind) or "не найдена"))
			end
			printed = #list
		end
		task.wait(REPORT_EVERY)
	end
end)

print("[test] СЕЙЧАС: выстрели из оружия 2-3 раза, потом вернись сюда")
task.wait(8)
print("[test] --- что поймали за 8 секунд ---")
print(Utils.shots.report())

-- ── шаг 2: без подписи ─────────────────────────────────────────────────────
-- У Dah это заведомо не сработает: подпись уже посчитана. Нужен как проверка,
-- что модуль вообще видит точку и умеет её переписать.
print("[test] --- шаг 2: подмена на выходе (без подписи) ---")
Utils.shots.aim = function()
	return POINT
end
print("[test] aim выставлен, выстрели ещё раз")

task.wait(6)
print("[test] --- результат шага 2 ---")
print(Utils.shots.report())
print("[test] если дробь не ушла в", POINT, "- это ожидаемо для подписанного канала")

-- ── шаг 3: через функцию подписи ───────────────────────────────────────────
print("[test] --- шаг 3: перехват функции подписи ---")
local sealed = Utils.shots.seal()
if sealed then
	print("[test] seal() ок: функция подписи найдена и обёрнута")
	local name = "?"
	pcall(function()
		name = sealed.module:GetFullName()
	end)
	print("[test] модуль подписи:", name)
	print("[test] выстрели ещё раз")
else
	warn("[test] seal() вернул nil: модуль подписи не нашёлся по имени")
	print("[test] вот что вообще есть похожего:")
	local found = false
	for _, item in ipairs(getinstances()) do
		local name = string.lower(tostring(item.Name))
		if string.find(name, "sign", 1, true) or string.find(name, "shot", 1, true) or string.find(name, "hash", 1, true) then
			print("        ", item:GetFullName())
			found = true
		end
	end
	if not found then
		print("         ничего: пришли этот вывод, добавлю поиск по содержимому")
	end
end

task.wait(8)
print("[test] --- результат шага 3 ---")
print(Utils.shots.report())

-- ── шаг 4: убрать всё ─────────────────────────────────────────────────────
print("[test] --- шаг 4: снятие ---")
Utils.shots.aim = nil
print("[test] unseal:", Utils.shots.unseal())
task.cancel(watcher)
Utils.stop({ hard = true })
print("[test] stop(hard) ок, хуков не осталось:", Utils.running() == false)

print("")
print("[test] что важно написать в ответ:")
print("  1. ушла ли дробь в", POINT, "на шаге 3")
print("  2. ответил ли сервер чем-нибудь (кик, сообщение, тишина)")
print("  3. есть ли в отчёте строка Response и что в ней написано")
