local MPS = require(script.MPS)
require(script.scoring)
require(script.weapons)
require(script.store)
require(script.presets)
local Scanner = require(script.scanner)
local Prober = require(script.prober)
local Detect = require(script.detect)

MPS.scanner = Scanner
MPS.prober = Prober
MPS.detect = Detect

MPS.ready = false

function MPS.start(options)
	options = options or {}
	if options.hook ~= false then
		Scanner.attach()
	end
	Scanner.scan()
	Detect.verbose = options.verbose == true
	if options.weaponHook == true then
		Detect.weaponEquipHook(options.onWeaponChanged)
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
	MPS.stopHeldWatch()
	Prober.uninstall(options.hard)
	if options.hard then
		Scanner.restore()
	else
		Scanner.detach()
	end
	Scanner.clear()
	MPS.ready = false
	return MPS
end

function MPS.hunt(options)
	return Detect.find(options)
end

function MPS.channel()
	return Detect.found or Scanner.describe(Scanner.best())
end

function MPS.active()
	return Scanner.attached()
end

return MPS
