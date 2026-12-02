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
	Scanner.attach()
	Scanner.scan()
	Detect.verbose = options.verbose == true
	if options.weaponHook ~= false then
		Detect.weaponEquipHook(options.onWeaponChanged)
	end
	if options.hunt then
		Detect.find(options)
	end
	MPS.ready = true
	return MPS
end

function MPS.stop()
	Scanner.detach()
	Prober.setSpoof(false)
	Prober.release()
	MPS.ready = false
	return MPS
end

function MPS.hunt(options)
	return Detect.find(options)
end

function MPS.channel()
	return Detect.found or Scanner.describe(Scanner.best())
end

MPS.start({ hunt = false })

return MPS
