--!nolint
local MPS = require(script.MPS)
require(script.scoring)
require(script.weapons)
require(script.store)
require(script.presets)
local Scanner = require(script.scanner)
local Prober = require(script.prober)
local Shots = require(script.shots)
local Detect = require(script.detect)

MPS.scanner = Scanner
MPS.prober = Prober
MPS.detect = Detect
MPS.shots = Shots

MPS.ready = false

function MPS.start(options)
	options = options or {}
	if options.hook ~= false then
		Scanner.start()
	end
	Scanner.scan()
	Detect.verbose = options.verbose == true
	if options.weaponHook == true then
		Detect.onEquip(options.onWeaponChanged)
	end
	if options.hunt then
		Detect.find(options)
	end
	MPS.ready = true
	return MPS
end

function MPS.stop(options)
	options = options or {}
	Detect.unplug()
	MPS.unwatchHeld()
	Shots.unseal()
	Shots.wipe()
	Prober.teardown(options.hard)
	if options.hard then
		Scanner.unhook()
	else
		Scanner.mute()
	end
	Scanner.wipe()
	MPS.ready = false
	return MPS
end

function MPS.find(options)
	return Detect.find(options)
end

function MPS.channel()
	return Detect.hit or Scanner.info(Scanner.top())
end

function MPS.running()
	return Scanner.hooked()
end


-- ссылку держим в окружении экзекутора: повторный запуск должен уметь снять прошлые хуки
local shared = nil
if type(getgenv) == "function" then
	local fine, env = pcall(getgenv)
	if fine and type(env) == "table" then
		shared = env
	end
end
if shared and rawget(shared, "MPS_UTILS") == nil then
	shared.MPS_UTILS = MPS
end
-- в некоторых сборках чанки видят общий _G: кладём и туда, если он не readonly
pcall(function()
	if rawget(_G, "MPS_UTILS") == nil then
		_G.MPS_UTILS = MPS
	end
end)

return MPS
