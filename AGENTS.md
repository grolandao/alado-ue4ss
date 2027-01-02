# AGENTS.md — alado-ue4ss

Machine-oriented context for coding agents. Human docs are in Portuguese; this file is self-sufficient for most tasks and
routes to them for the rest. When this file and a source file disagree, the source file wins: report the mismatch.

## 0. FACTS

```yaml
project: UE4SS (Lua + C++ mod loader for Unreal Engine) for the Palworld DEDICATED SERVER on Linux x86_64
game: {version: 1.1.1, steam_app: 2394010, steam_build: 27406539, engine: UE 5.1}
game_binary:
  path: Pal/Binaries/Linux/PalServer-Linux-Shipping
  sha256: 0ff59e0565e230a499a08d362c54473b1395013898ddb7e18263d193dfc8bdc5
  type: ELF EXEC, non-PIE (addresses are absolute, no ASLR slide), stripped
base: {repo: XarminaEu/ue4ss-linux, commit: e87756a8dcbd189b7728f6f0ebcb380915b5d4a1}
repo_contains: patches + config + scripts + docs + sample mods (NOT the UE4SS source tree)
source_tree: .trabalho/fonte (gitignored; exists only after scripts/compilar.sh has run once)
build_output: saida/ (gitignored)
lib: {file: libUE4SS.so, sha256: see SHA256SUMS, max_glibc: "2.26", gui: off, input: off, config: Game__Shipping__Linux64}
lua: "5.4"
not_supported: [game client, Windows server, Windows DLL mods, any other game build]
```

## 1. HARD RULES

1. Never use an address from this repo on another game build. Run `scripts/verificar.sh <server>` first. A wrong address
   crashes the server, sometimes hours later.
2. Never try new game functions on a live/production server. Use a separate test install (section 5).
3. Do not start, stop, restart or install into a server the user did not tell you to touch.
4. Never overwrite `libUE4SS.so` or a mod `main.so` while the server process is running.
5. Never edit `Pal/Saved` or `PalWorldSettings.ini` while the server is running (the game rewrites the ini on exit).
   Never delete only `Players/*.sav`: the player can no longer log in, `Level.sav` also references the character.
6. Never print or commit `AdminPassword`, `ServerPassword`, IPs, tokens or player UIDs.
7. Do not invent class, field or function names. Look them up (section 4). A wrong field name fails SILENTLY.
8. "Loads without crashing" is not "works": without a connected player no Pals load, and damage, capture, death, chat and
   on-screen messages are not exercised. State what was not tested.
9. Commits, PRs and docs carry no AI co-author trailer or AI attribution. Commit/push only when the user asks.
10. Docs and code comments are in Portuguese; keep that language when editing them. Log tag is `[alado]`.

## 2. ROUTING

| Task | Read | Edit |
|---|---|---|
| write a Lua mod | sections 4, 6, 7; `exemplos/OlaPalworld/Scripts/main.lua` | new dir outside or in `exemplos/` |
| write a C++ mod | sections 4, 8; `exemplos/OlaNativo/` | copy of that dir |
| cancel/block a game action | section 8 (Lua cannot cancel) | C++ mod |
| find a class/function/field | section 4 | - |
| change game tables (drops, chests, levels) | `docs/guia-de-mods.md` §12 (C++: edit `UDataTable::GetRowMap()` values in place; or a pak built with `repak`) | outside this repo |
| crash / `sinal 11` | section 9 | - |
| game updated, addresses broken | section 10; `docs/atualizar-palworld.md` | `config/UE4SS_Addresses.ini`, `scripts/verificar.sh`, docs |
| change UE4SS itself | section 11; `docs/correcoes.md` | `patches/` |
| meaning of an address | `docs/enderecos.md` | - |
| UE struct member offsets (387 fields, 35 classes) | `docs/layout-memoria.md`, `config/MemberVariableLayout.ini` | - |
| settings / env vars / hook toggles | `docs/configuracao.md`, `config/UE4SS-settings.ini` | - |
| known limits, recipes, long form | `docs/guia-de-mods.md` | - |
| generic UE4SS Lua API | `.trabalho/fonte/docs/lua-api/**` or same path in the base repo | - |

Search tip: docs are in Portuguese. gancho=hook, correção=fix, queda=crash, endereço=address, posição=offset,
trava=lock, saída=output, fonte=source, jogador=player.

## 3. COMMANDS

```bash
scripts/compilar.sh                              # build lib -> saida/libUE4SS.so (needs git + docker, ~5 GB; first run is long)
MOD=path/to/MyMod scripts/compilar.sh            # build C++ mod -> saida/Mods/MyMod/libs/main.so
SIMBOLOS=1 scripts/compilar.sh                   # lib with -g -> saida/libUE4SS-simbolos.so (addr2line)
JOBS=4 scripts/compilar.sh                       # limit parallelism if RAM is short
scripts/instalar.sh /path/PalServer [lib.so]     # refuses if server is running or build differs; backs up to ue4ss/anterior-<date>/
scripts/verificar.sh /path/PalServer             # read-only check; exit 0 = ok
scripts/verificar.sh --so-o-jogo /path/PalServer # only checks the game build
scripts/comparar-enderecos.py OLD_EXE NEW_EXE    # ports addresses to a new build; prints ini, edits nothing
(cd saida && sha256sum -c ../SHA256SUMS)         # reproducible build: must match if patches are unchanged
```

`/path/PalServer` = directory containing `PalServer.sh`.

Runtime layout, under `<PalServer>/Pal/Binaries/Linux/ue4ss/`:

```
libUE4SS.so  UE4SS_Addresses.ini  MemberVariableLayout.ini  UE4SS-settings.ini
UE4SS.log                        main log (truncated on each start)
Mods/mods.txt                    "Name : 1" on, "Name : 0" off
Mods/<Name>/enabled.txt          alternative switch; starts the mod even if mods.txt says 0
Mods/<Name>/Scripts/main.lua     Lua entry point
Mods/<Name>/libs/main.so         C++ entry point (NOT dlls/main.dll)
Mods/shared/                     shared Lua libs (UEHelpers); copy from assets/Mods/shared of the base
```

## 4. DISCOVER GAME SYMBOLS

There is no public SDK. Generate a symbol list on a TEST server:

1. Install `exemplos/ListarClasses`, enable it, start the server, wait about 60 s after mods load.
2. Read `Mods/ListarClasses/classes.txt` (2,088 classes, ~24.6k lines, ~1.3 MB). Grep it; do not load it whole.

```
PalPlayerState : PlayerState                  <- class : superclass
  0x06E0 IntProperty PvPItemCount             <- offset type name
  fn EnterChat_Receive(Message:StrProperty, Category:ByteProperty)   <- params in order; ReturnValue is listed too
```

```bash
grep -n 'fn .*Teleport' classes.txt                               # find functions
awk '/^PalPlayerState :/{p=1} p&&/^$/{exit} p' classes.txt        # print one class block
awk '/^[^ ]/{c=$1} /fn EnterChat_Receive/{print c}' classes.txt   # owner class of a function
```

Inherited members are listed only in the superclass: walk up the `:` chain. Engine classes: change `FILTRO` in the mod.
Built-in dumpers (call from a mod inside `ExecuteInGameThread`, test server only, each stalls <1 s):

| Call | Output under `ue4ss/` | Use |
|---|---|---|
| `GenerateSDK()` | `CXXHeaderDump/*.hpp` (2,289 files, 17 MB) | structs, enums, exact signatures: grep `Pal.hpp`, `Pal_enums.hpp` |
| `GenerateLuaTypes()` | `Mods/shared/types/*.lua` | LuaLS annotations |
| `DumpAllObjects()` | `UE4SS_ObjectDump.txt` (~68 MB on an empty server) | Blueprints, live objects |

`GenerateSDK()`/`GenerateLuaTypes()` crash on libs without fix 16.

Name mapping: C++ `APalPlayerState`/`UPalUtility`/`FPalDamageInfo` -> reflection name without the A/U/F prefix.
Function path `/Script/Pal.<Class>:<Function>`. Class default object `/Script/Pal.Default__<Class>`. Blueprint classes
`/Game/..._C`.

Suffix semantics: `_ToServer` client request executed on server; `_ToClient` server to one client; `_ToAll` multicast;
`_ServerInternal`/`_InServer` server only; `_InClient`/`OnRep_*` client only, no effect on a server.
Existence does not imply an implementation: some debug functions are empty in Shipping builds.

Entry points:

| Need | Path |
|---|---|
| game state (also valid as WorldContextObject) | `FindFirstOf("PalGameStateInGame")`, cache it |
| connected players | `gs.PlayerArray` -> `PalPlayerState` |
| controller | `ps:GetPlayerController()` |
| static helpers | `StaticFindObject("/Script/Pal.Default__PalUtility")` |
| guilds | `util:GetGroupManager(gs).GuildMap` (TMap) |
| buildings, chests | `util:GetMapObjectManager(gs)` |
| spawn | `util:GetNPCManager(gs)` |
| server rules | `util:GetGameSetting(gs)` |

## 5. TEST LOOP

```bash
steamcmd +force_install_dir "$T" +login anonymous +app_update 2394010 validate +quit   # must be build 27406539
scripts/instalar.sh "$T"
cp -r exemplos/OlaPalworld "$T/Pal/Binaries/Linux/ue4ss/Mods/"
echo "OlaPalworld : 1" >> "$T/Pal/Binaries/Linux/ue4ss/Mods/mods.txt"
cd "$T" && timeout -s TERM 90 env LD_PRELOAD="$T/Pal/Binaries/Linux/ue4ss/libUE4SS.so" \
  ./Pal/Binaries/Linux/PalServer-Linux-Shipping Pal -port=8221 \
  -useperfthreads -NoAsyncLoadingThread -UseMultithreadForDS > out.log 2>&1
grep -aE '\[Lua\] \[|sinal|\[alado\]|Error' out.log
```

- `$T` must be absolute (`LD_PRELOAD`). Steam only serves the current build; if it is no longer 27406539 see section 10.
- Use `grep -a`: console output contains bytes that make grep treat it as binary.
- `-NoAsyncLoadingThread` is required: the Lua lock (fix 10) was only validated with it.
- `sinal 11` in the log = crash. Exit after SIGTERM is normal shutdown.
- `skipping` / `not found or not installed` lines for a Lua-only mod are the C++ pass ignoring it, not an error.
- Log line format for `print("[X] y\n")`: `[Lua] [X] y`. Always end `print` with `\n`.

## 6. LUA API: SEMANTICS THAT DIFFER FROM EXPECTATION

```lua
RegisterHook("/Script/Pal.Class:Func", pre, post)  -- params wrapped: ctx:get(), p:get(), p:set(v)
ExecuteInGameThread(fn)                            -- next frame, game thread
LoopAsync(ms, fn)                                  -- other thread; return true stops, false continues
NotifyOnNewObject("/Script/Pal.PalPlayerCharacter", fn)
StaticFindObject(path)  FindFirstOf(short)  FindAllOf(short)  ForEachUObject(fn)
obj:IsValid() obj:GetFullName() obj:GetFName():ToString() obj:GetClass() obj:GetAddress() obj:IsClass()
class:ForEachProperty(fn) class:ForEachFunction(fn) class:GetSuperStruct() prop:GetOffset_Internal()
```

- `RegisterHook` CANNOT cancel the original. Alternatives: mutate a numeric param in `pre`; change state before; undo after;
  or a C++ mod (section 8).
- For Blueprint (`/Game/...`) functions the 2nd argument runs AFTER and the 3rd is ignored.
- `RegisterHook` throws if the UFunction is not loaded yet: retry with a delay.
- `NotifyOnNewObject` also fires for subclasses, accepts invalid paths silently, and fires before fields are filled.
- Unknown field: returns an INVALID OBJECT, not nil, no error. Symptom in logs: `TrivialObject: 0x...`. `if x == nil` does
  not catch it.
- `FindAllOf` returns nil when empty, and does not return native `Class` objects (use `ForEachUObject` + `obj:IsClass()`).
- `FindFirstOf("World")` may return a level-instance world: use `gs:GetWorld()`.
- FString/FName need `:ToString()`. TArray is 1-based, `#arr`. TMap: `map:ForEach(function(k, v) v:get() end)`.
- Struct arguments: pass a plain table (`{A=,B=,C=,D=}`, `{X=,Y=,Z=}`), never a struct object read from the game.
- Do not grow a TArray from Lua. Do not read arrays of structs; use a per-item getter if the game has one.
- `FName(text)` is interned forever: do not build unbounded unique texts (timestamps).
- `pcall` does not stop SIGSEGV, and errors from RPCs on a leaving player can escape it: check the controller too.
- Each mod has its own Lua state. `require` caches: set `package.loaded[x] = nil` to reload.
- Mod dir: `debug.getinfo(1, "S").source:match("^@(.*)[/\\]Scripts[/\\]")`.

Threading (fix 10): one global lock, only one Lua chunk runs at a time, so a heavy `LoopAsync` body stalls the game thread.
Canonical loop:

```lua
LoopAsync(5000, function()
    ExecuteInGameThread(function()
        local ok, err = pcall(work)
        if not ok then print("[MyMod] ERROR " .. tostring(err) .. "\n") end
    end)
    return false
end)
```

Create loops only at mod load, not inside hooks. Do not nest `ExecuteInGameThread`. `ExecuteWithDelay` stopped firing after
~1 h on an older UE4SS; not retested here. `ExecuteInGameThreadWithDelay` and `LoopInGameThreadWithDelay` exist and passed
a short test only.

Performance budget: 16.7 ms per frame (60 FPS cap). `PlayerArray` 0.04 ms; `FindAllOf`/`FindFirstOf` ~70 ms at 413k objects
(13-16 ms at 157k). Never put them in loops or frequent hooks. Cache only session-long objects (GameState, managers),
rechecking `IsValid()`. Never cache players, Pals or buildings: store the UID.

## 7. LUA RECIPES

`ps`=PalPlayerState `pc`=PalPlayerController `gs`=PalGameStateInGame `util`=PalUtility CDO. Game thread only.
Used in production on earlier builds; names and signatures rechecked on 1.1.1.

```lua
-- chat command: prefix "!" ("/" is taken by the game). Never modify `msg`: it broke chat for everyone.
RegisterHook("/Script/Pal.PalPlayerController:EnterChat_Receive", function(ctx, msg) local s = msg:get():ToString() end)

-- private toast: <= ~80 chars, no emoji, only when ps.bIsCompleteLoadInitWorldPartition_InServer is true
pc:SendLog_ToClient(2, 1, FName(text), {})
gs:BroadcastServerNotice(text)          -- everyone, screen center
util:SendSystemAnnounce(gs, text)       -- everyone, chat

-- give item; CHECK the result: 0/1 ok, 4/6/16 no space, 15 unknown item. Full inventory raises no error.
local r = ps:GetInventoryData():AddItem_ServerInternal(FName("Wood"), 10, false, 0.0, true)

-- teleport (cm). Player must be dismounted first: teleporting a mount crashed the server.
local c, h = ps.SyncTeleportComp, math.rad(yaw) / 2
if c:IsValid() and not c:IsTeleporting() then
    c:SyncTeleport({ Location = {X=x,Y=y,Z=z}, Rotation = {X=0,Y=0,Z=math.sin(h),W=math.cos(h)},
        bIsFadeInSkip = false, bIsFadeOutSkip = false, bIsPlaySyncTeleportStartSE = false })
end

-- wild Pal; gets a body only with a player nearby
local npc = util:GetNPCManager(gs)
npc:SpawnNPCForServer({ ControllerClass = npc.NPCAIControllerBaseClass, CharacterID = FName("SheepBall"),
    Level = 10, Location = {X=x,Y=y,Z=z}, Yaw = 0.0 }, nil)

-- PvP damage: numeric fields of FPalDamageInfo can be changed in the pre-hook
RegisterHook("/Script/Pal.PalPlayerController:DamageReactionComponent_ProcessDamage_ToServer_ToEnemyPlayer",
    function(ctx, info) local d = info:get(); d.NativeDamageValue = math.floor(d.NativeDamageValue / 2) end)
```

UID = the 4 `ps.PlayerUId` ints A,B,C,D as unsigned `%08X`, concatenated. Names change; key data by UID. Authorize admin
commands by UID allowlist.

Forbidden calls:

| Call | Effect |
|---|---|
| `SpawnCharacterForCutscene` | crash |
| `FUObjectArray::AllocateSerialNumber` (C++), or anything that calls it | crash; compare index + object name instead |
| `DisposeSelf_ServerInternal` on buildings | orphan object, later crash |
| `BeginDeferredActorSpawnFromClass` with an empty transform | crash |
| `SendScreenLogToClient`, `RequestSpawnMonsterForPlayer` | no-op in Shipping |

## 8. C++ MODS

Template: `exemplos/OlaNativo` (complete C++-only mod, no Lua needed: chat commands, private reply, cancel, `config.ini`,
build-guarded fixed address; builds and runs on 1.1.1). Folder name MUST equal the CMake target name. Always build with
`MOD=... scripts/compilar.sh`: ABI depends on the same compiler, flags and headers as the lib. Rebuild when the lib changes.
Exports: `start_mod`, `uninstall_mod`. Strings are UTF-16: `STR("...")` is `u"..."`; use `ensure_str` to convert.

Lifecycle: constructor (no Unreal API yet) -> `on_unreal_init` (resolve + hook) -> `on_lua_start` (called per Lua mod;
`lua.register_function(name, fn)`) -> `on_update` (NOT the game thread; do not touch game objects) -> destructor (restore hooks).

Cancel a UFunction by swapping its native pointer:

```cpp
UFunction* f = UObjectGlobals::StaticFindObject<UFunction*>(nullptr, nullptr, STR("/Script/Pal.Class:Func"));
// require f && f->HasAnyFunctionFlags(EFunctionFlags::FUNC_Native)
FNativeFuncPtr orig = f->GetFuncPtr();
f->SetFuncPtr(&Thunk);                       // void Thunk(UObject* Context, FFrame& Stack, void* RESULT_DECL)
```

- `Stack.Code() == nullptr`: called through ProcessEvent/RPC; params are at `Stack.Locals()`. Returning without calling `orig`
  cancels (verified: cancelling `EnterChat_Receive` keeps the message out of the public chat). Fill `RESULT_DECL` first if the function returns a value.
- `Stack.Code() != nullptr`: called from Blueprint bytecode; params not evaluated yet. ALWAYS call `orig`. To read: save
  `Stack.Code()`, evaluate with `Stack.Step(Stack.Object(), buf)`, restore `Stack.Code()`, call `orig`.
- Direct C++ calls inside the game bypass this hook. Client requests (`_ToServer`) never do.
- One owner per function. On unload restore only if `GetFuncPtr() == &Thunk`.
- Param/field offset: `obj_or_func->GetPropertyByNameInChain(STR("Name"))->GetOffset_Internal()`, resolved once at init.
  If missing, log and do not install the hook. Do not hardcode: one field moved 0x788 -> 0x798 between 1.0.5 and 1.1.1.
- No `pcall`: SIGSEGV kills the server and `try/catch` does not catch it. Still wrap your code in `try/catch(...)`, because
  an exception escaping into the game also aborts.
- Any UObject* read from a field needs a liveness check: index in range, `FUObjectArray::IndexToObject(i)->GetUObject() == obj`,
  `FUObjectArray::IsValid(item, false)`. Never store game objects between calls.
- Call a game function: zeroed `alignas(16) uint8_t buf[256]` (check `fn->GetStructureSize() <= 256`), write params at their
  offsets, `obj->ProcessEvent(fn, buf)`. FString/TArray in memory = `{void* data; int32 num; int32 max}`; FString `num` counts
  the terminator. If the native function is a `FUNC_BlueprintEvent`, resolve the override first
  (`obj->GetFunctionByNameInChain(fn->GetNamePrivate())`): calling the base one silently does nothing. A C++ exception must never
  cross from one `.so` to another (abort). See `avisar()` and `texto_de()` in the template.
- `config.ini` in the mod folder is copied to `saida/Mods/<Name>/` by the build script; the template finds its own folder with
  `dladdr`.
- Lua is optional. C++ -> Lua: push to a mutex-protected queue and let Lua poll. Do not call Lua from a native hook.
- Fixed address read: `*reinterpret_cast<const int32_t*>(0xc308238 + 0x24)` = GUObjectArray element count (verified equal
  to `FUObjectArray::GetNumElements()`).

Addresses, build 27406539 only (source of truth: `config/UE4SS_Addresses.ini`):

```
GUObjectArray 0xc308238 | GMalloc 0xc232c78 | GNatives 0xc306a60
FName::ToString 0x7b232f0 | FName::FName 0x7b21e70 | StaticConstructObject_Internal 0x7d663e0
UObject::ProcessEvent 0x7d2c050 (vtable +0x268) | ProcessInternal 0x7d2b340 | ProcessLocalScriptFunction 0x7d2b460
UEngine::Tick 0xa573670 (vtable +0x300)
```

UObject: ObjectFlags +0x8, InternalIndex +0xC, ClassPrivate +0x10, NamePrivate +0x18, OuterPrivate +0x20.
Linux-only difference: `FProperty::ArrayDim` 0x34, `ElementSize` 0x38 (Windows 0x38/0x3C).

Resolution preference: Lua name > C++ reflection name > fixed offset > fixed address.

## 9. DEBUGGING

| Symptom | Check first |
|---|---|
| no `[UE4SS]` lines at all | `LD_PRELOAD` path not absolute, or host panel strips it |
| crash at boot | `scripts/verificar.sh`: wrong game build or modified ini |
| mod absent from log | `mods.txt` name vs folder name; `Scripts/main.lua` / `libs/main.so` path |
| hook never fires | wrong function for that action; log sibling functions and repeat the action in game |
| `TrivialObject: 0x...` | field does not exist in that class |
| `undefined symbol` loading `.so` | mod built against another lib version |
| value changes then reverts | game overwrites it; use the game's own function |
| private message not shown | client still loading, or text too long |
| works in test, crashes hours later | stale object kept, loop calling functions on actors, loop created inside a hook |

Crash output: `[alado] sinal 11: RIP=... (<module>+0xOFFSET) addr=...` followed by `#N <module>+0xOFFSET`.
- Module `libUE4SS.so`: `SIMBOLOS=1 scripts/compilar.sh`, then `addr2line -f -C -e saida/libUE4SS-simbolos.so 0xOFFSET`.
  Quick look without symbols: nearest entry in `nm -DC --defined-only libUE4SS.so`.
- Module `main.so`: the C++ mod.
- Module `PalServer-Linux-Shipping`: wrong address/offset, or a bad object/argument passed by a mod.
- First frames are the signal handler itself; start at the frame right after libc's.

Isolate: disable all mods, re-enable by halves, then do the same with hooks.

## 10. PORT TO A NEW GAME BUILD

Requires the OLD executable matching the current ini.

1. `scripts/comparar-enderecos.py OLD NEW` -> new values. Few votes or `NÃO ACHEI` = verify in a disassembler.
2. Update `config/UE4SS_Addresses.ini` (some keys are duplicated under two names: keep both equal).
3. Update `BUILD_STEAM` and `SHA_JOGO` in `scripts/verificar.sh`.
4. `MemberVariableLayout.ini` changes only if the engine version changes. `libUE4SS.so` needs no rebuild (same lib code
   worked from 1.0.5 to 1.1.1).
5. Update `docs/enderecos.md`, `README.md`, this file (sections 0 and 8), `CHANGELOG.md`.
6. Test: every address is echoed at boot, no `sinal 11`, `ExecuteInGameThread` works, 30+ min with real mods.
7. Mods: Lua by name usually survives; recheck C++ with fixed offsets/addresses; rebuild data paks.

Do not enable `HookLoadMap` (computed address is wrong, crashes) or `HookAActorTick` (per actor per frame cost).

## 11. CHANGE UE4SS ITSELF

Fixes are patch files applied in filename order over the pinned commit. Each starts with a Portuguese header: symptom,
cause, solution. Map of patches to files:

| Patch | File in `.trabalho/fonte` |
|---|---|
| 00 reproducible build | `UE4SS/cmake/GenerateEmbeddedAssets.cmake` |
| 02 addresses from ini, 12 property types before mods | `UE4SS/src/UE4SSProgram.cpp` |
| 03 Itanium vtable, 04 member pointers | `deps/first/Unreal/include/Unreal/VersionedContainer/UnrealVirtualImpl/UnrealVirtualBaseVC.hpp` |
| 05 FName ctor | `deps/first/Unreal/include/Unreal/NameTypes.hpp` |
| 06 UTF-8 | `deps/first/Helpers/include/Helpers/String.hpp` |
| 07 full init, 11 virtual addresses from ini | `deps/first/Unreal/src/UnrealInitializer.cpp` |
| 09 crash diagnostics | `UE4SS/src/main_linux.cpp`, `LuaType/LuaUObject.cpp`, `Mod/LuaMod.cpp` |
| 10 Lua lock | `UE4SS/src/Mod/LuaMod.cpp`, `deps/first/LuaMadeSimple/src/LuaMadeSimple.cpp` |
| 13 exit, 15c, 15d | `UE4SS/src/Mod/LuaMod.cpp` |
| 15a object pool | `deps/first/Unreal/include/Unreal/Searcher/ObjectSearcher.hpp` |
| 15b hook fast path | `deps/first/Unreal/include/Unreal/Hooks/Internal/DetourInstance.hpp` |
| 16 SDK generator name clash | `UE4SS/src/SDKGenerator/Generator.cpp` |

Fixes 1 and 14 are linker flags in `scripts/compilar.sh`; fix 8 is in `config/MemberVariableLayout.ini`.

Create a patch (the tree already has all patches applied, uncommitted):

```bash
git -C .trabalho/fonte add -u                                     # snapshot current state in the index
# edit files under .trabalho/fonte, build, test
git -C .trabalho/fonte diff > patches/17-nome-curto.patch         # only your change; then prepend the header
```

GOTCHAS:
- `compilar.sh` resets the tree and reapplies patches only when the patch set changes. Hand edits in `.trabalho/fonte` are
  therefore compiled silently, and LOST as soon as any patch file changes. Save them as a patch.
- Any patch change alters the lib hash: update `SHA256SUMS`, `CHANGELOG.md`, `docs/correcoes.md`, and the version.
- 1.0.0 = the lib used in production + fix 16 (dumpers only). `CHANGELOG.md` lists the differences.
- Keep linker flags `-Bsymbolic` and the runtime-only `--exclude-libs`: removing either breaks boot or C++ mods.

## 12. DONE CRITERIA

- Lua: `luac5.4 -p file.lua` passes; mod loads on the test server; expected log line seen; no `sinal`.
- C++: builds with the script; `nm -D` shows `start_mod` and `uninstall_mod`; hook install line logged.
- Lib: hash matches `SHA256SUMS` (or it was updated on purpose); sample mods still run.
- Docs: relative links resolve; no private data; README/CHANGELOG updated when behavior changes.
- Report explicitly what was NOT verified (connected player, long uptime, production load).
