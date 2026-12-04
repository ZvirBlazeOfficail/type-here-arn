# mps-utils

Utility modules for finding the MousePos channel of a hood game. No UI, no drawing.
Everything is a module: the host script decides what to do with the result.

## Install

```lua
local Utils = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/mps-utils/init.luau"))()
Utils.start({ verbose = true })
print(Utils.detect.report())
```

`init.luau` loads the sibling modules through `require(script.X)`, so the folder must be
loaded together (executor folder load, or `loadstring` of a bundle built from these files).

## Modules

| file | what it does |
|---|---|
| `MPS.luau` | core: l33t tokenize, path finder, remote lookup, mouse position, stat read, fs/json helpers |
| `scoring.luau` | key/name scoring, remote classification, call signature |
| `weapons.luau` | held tool detection, backpack tools, tool stats, weapon score, ammo/cooldown lookup, held-change signal |
| `scanner.luau` | `__namecall` spy, candidate registry, template capture, ranking |
| `prober.luau` | active `mouse.Hit` spoof, marker sweep, single probe, outgoing hold |
| `detect.luau` | pipeline: weapon tracking, hunt, send, export, report |
| `store.luau` | profile json, channel export, clipboard |

## Weapon detection

Hoods keep the weapon in the character and its stats in the tool:

```
Players.LocalPlayer.Backpack["[Double-Barrel SG]"].Ammo            -- IntValue
Players.LocalPlayer.Backpack["[Revolver]"].ShootingCooldown        -- NumberValue
```

```lua
Utils.heldLabel()                       -- "[Revolver]"
Utils.stripBrackets(Utils.heldLabel())      -- "Revolver"
Utils.heldInfo()                    -- { name, score, ammo, cooldown, stats, isWeapon }
Utils.ammo({ "Revolver", "[Revolver]" })
Utils.cooldown({ "Revolver", "[Revolver]" })
Utils.armed(Utils.heldInfo())
Utils.watchHeld(function(name, profile) print("equipped", name) end)
```

A tool counts as a weapon when its name matches a weapon word or it exposes
`Ammo` / `ShootingCooldown` / `Damage`; a plain Tool is still returned by
`heldTool()` with `score = 0`.

## Hunt

```lua
local channel = Utils.hunt({ listen = 3, spoofTime = 0.4 })
print(channel.path, channel.key, channel.vectorArg, channel.level)
Utils.export()
```

Order: listen for real calls, compare vectors with `mouse.Hit`, then spoof `mouse.Hit`
with a marker, then probe remaining candidates. `CONFIRMED` means the spoofed position
reached the server through that remote.

## Send

```lua
Utils.detect.send(Vector3.new(0, 0, 0))     -- uses captured template
Utils.prober.hold(channel.entry, position)  -- rewrite outgoing mouse position instead
Utils.prober.release()
```

## Bundle

`mps-utils.bundle.luau` is generated from the modules (`python3 tools/build_bundle.py`) and is
the file to ship as one `loadstring`:

```lua
local Utils = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/mps-utils/mps-utils.bundle.luau"))()
EQUIP() -- your own equip
local channel = Utils.hunt({ listen = 3 })
print(channel.path, channel.key, channel.vectorArg)
```

Modules require each other through `script.Parent`, so for the folder form use
`init.luau`; for a single file use the bundle.

## Presets

Known channels from the hoods-info analysis are available without scanning:

```lua
Utils.presets()                     -- boom, ders, des, zhd, zea, glitch, dah
Utils.presetFor("zhd").key          -- "Z33H00DM2U4SEP0S^2"
Utils.applyPreset(Utils.presetFor("boom"))
```

## Coexistence

Загрузка модуля ничего не меняет в игре: `require` не ставит хуки, не пишет в `_G`,
не создаёт соединений. Работа начинается только после `Utils.start()`.

```lua
local Utils = loadstring(...)()   -- чисто: хуков нет, active() == false
Utils.start({})                   -- поднимает __namecall-спай
Utils.hunt({ listen = 3 })
Utils.stop()                      -- хук остаётся, но мгновенно молчит
Utils.stop({ hard = true })       -- снимает хуки через restorefunction
```

Что важно для скрипта, который запускается после:

| пункт | поведение |
|---|---|
| порядок хуков | наш хук вызывает сохранённый `original`, поэтому чужие `__namecall`-хуки продолжают работать |
| чужие вызовы | `checkcaller()` + `spy.enabled` в начале хука: после `stop()` накладных расходов нет |
| глобалы | `_G`, `getgenv()`, `shared` не трогаем |
| сеть | дополнительных пакетов нет, только перехват существующих |
| соединения | слежение за оружием — опционально (`weaponHook = true`), снимается `stop()` |
| файлы | только по явному вызову `export()` / `storeProfile()` |
| повторный запуск | `start()` можно звать снова после `stop()` |

Проверено на моке (`/tmp/lifecycle.luau`):

```
A. require: namecall=false index=false active=false
B. start(): hook=true, found=ReplicatedStorage.MainEvent
C. stop(hard) без чужих хуков: цепочка чиста, restored=1
D. чужой хук + start(): канал найден, чужой счётчик растёт
E. stop(): хук висит, кэш пуст, чужой хук жив
F. stop(hard): наш хук снят, чужой жив
G. повторный start(): канал найден снова
H. финальный stop(hard): в цепочке только чужой хук, _G чист
```

`stop()` по умолчанию оставляет наш хук установленным (он сразу возвращает управление),
`stop({ hard = true })` снимает его через `restorefunction`. Жёсткое снятие делай только
если после тебя никто не держит ссылку на нашу цепочку — иначе можно обойти чужой хук,
установленный позже нашего.

