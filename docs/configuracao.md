# Configuração

[`config/UE4SS-settings.ini`](../config/UE4SS-settings.ini) é o arquivo da produção. Esta página explica o que ele tem de
diferente do padrão e o que faz cada opção.

## O que mudou em relação ao padrão

| Opção | Padrão | Aqui | Por quê |
|---|---|---|---|
| `EngineTickResolveMethod` | `Scan` | `VTable` | é o caminho que a correção 11 acerta: o endereço vem do `UE4SS_Addresses.ini` |
| `HookLoadMap` | 1 | **0** | o endereço calculado é de outra função, e ligar derrubava o servidor. Num dedicado o mapa carrega antes dos mods, então não faz falta |
| `HookInitGameState` | 1 | **0** | só acontece no boot, antes dos mods; endereço não validado |
| `HookAActorTick` | 1 | **0** | chamaria código a cada quadro de cada ator: caro demais |
| `HookGameViewportClientTick` | 1 | **0** | é da janela do jogo; servidor não tem |
| `HookUStructLink` | 1 | **0** | sem uso no servidor |
| `DebugLogLevel` | não existe | 2 | acrescentado ao arquivo |

## Ganchos

Um gancho desvia uma função do jogo para o UE4SS, que avisa os mods.

| Opção | Aqui | O que permite aos mods |
|---|---|---|
| `HookUObjectProcessEvent` | 1 | receber toda `UFunction` executada |
| `HookProcessInternal` | 1 | `RegisterHook` em funções de Blueprint |
| `HookProcessLocalScriptFunction` | 1 | o mesmo, em Blueprint que chama Blueprint |
| `HookEngineTick` | 1 | `ExecuteInGameThread`, uma vez por quadro |
| `HookBeginPlay` | 1 | saber quando um ator entra no mundo |
| `HookEndPlay` | 1 | saber quando um ator sai do mundo |
| `HookProcessConsoleExec` | 1 | comandos de console próprios |
| `HookCallFunctionByNameWithArguments` | 1 | funções chamadas por texto |
| `HookLocalPlayerExec` | 1 | comandos do jogador local; quase sem uso num dedicado |
| `HookLoadMap`, `HookInitGameState`, `HookAActorTick`, `HookGameViewportClientTick`, `HookUStructLink` | 0 | ver a tabela acima |

`FExecVTableOffsetInLocalPlayer = 0x28` diz onde, no jogador local, fica a tabela usada pelo `HookLocalPlayerExec`.

## Opções gerais

| Seção | Opção | Aqui | O que faz |
|---|---|---|---|
| General | `DefaultExecuteInGameThreadMethod` | `EngineTick` | quando rodam as tarefas do `ExecuteInGameThread`. Com `ProcessEvent`, a fila era conferida em cada uma das ~25 mil chamadas por segundo; com `EngineTick`, uma vez por quadro |
| General | `bUseUObjectArrayCache` | `true` | mantém listas prontas de classes e atores para buscas rápidas. A correção 15a tornou isso barato |
| General | `EnableHotReloadSystem`, `HotReloadKey` | 1, `R` | recarregar mods com Ctrl+R; só funciona com um terminal ligado ao servidor |
| General | `EnableAutoReloadingLuaMods` | 0 | recarregar quando um arquivo muda. Não use em produção |
| General | `UseCache`, `InvalidateCacheIfDLLDiffers` | 1, 1 | guarda o resultado das buscas por assinatura e refaz quando a lib muda |
| General | `SecondsToScanBeforeGivingUp` | 30 | tempo máximo da busca por assinatura |
| General | `DoEarlyScan` | 0 | buscar assim que o jogo abre |
| General | `DefaultFNameToStringMethod` | `Scan` | como converter nomes em texto; aqui o endereço vem do `.ini` |
| Overrides | `ModsFolderPath`, `ControllingModsTxt` | vazio | outra pasta de mods, ou outro `mods.txt` |
| EngineVersionOverride | `MajorVersion`, `MinorVersion` | vazio | o porte já assume a Unreal 5.1, a do Palworld |
| Threads | `SigScannerNumThreads` | 8 | threads da busca por assinatura, só no boot |
| CrashDump | `EnableDumping`, `FullMemoryDump` | 1, 0 | registro de quedas |
| Debug | `ConsoleEnabled`, `GuiConsole*`, `GraphicsAPI`, `RenderMode` | padrão | janela de depuração; esta lib é compilada sem ela |
| ObjectDumper, CXXHeaderGenerator, UHTHeaderGenerator | todas | padrão | só para quem extrai as classes do jogo |

## Variáveis de ambiente

| Variável | Efeito |
|---|---|
| `LD_PRELOAD` | carrega a lib; é a única obrigatória |
| `UE4SS_MODS_PATHS` | outras pastas de mods, separadas por `;` |
| `UE4SS_DEBUG=1` | mensagens detalhadas da inicialização |
| `UE4SS_LIMITED_INIT=1` | volta ao modo limitado do porte original (correção 7); só para diagnóstico |

## Argumentos do Palworld

| Argumento | Por quê |
|---|---|
| `-NoAsyncLoadingThread` | **recomendado.** A trava do Lua (correção 10) só foi validada com ele |
| `-useperfthreads -UseMultithreadForDS` | desempenho do próprio Palworld; não têm relação com o UE4SS |
