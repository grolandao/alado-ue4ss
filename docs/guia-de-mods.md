# Guia de mods para o servidor de Palworld

Como criar, compilar, testar e manter mods para o **servidor dedicado de Palworld no Linux** com o `alado-ue4ss`. Junta
as receitas que usamos em produção e os limites que descobrimos, muitos deles derrubando o servidor.

> Os endereços e as posições de memória valem para o **Palworld 1.1.1, build Steam 27406539**. Os exemplos em Lua usam
> nomes, não endereços, e por isso resistem melhor às atualizações.

**Conteúdo**

1. [O que um mod de servidor consegue fazer](#1-o-que-um-mod-de-servidor-consegue-fazer)
2. [Escolha o tipo de mod](#2-escolha-o-tipo-de-mod)
3. [Prepare um servidor de teste](#3-prepare-um-servidor-de-teste)
4. [Seu primeiro mod em Lua](#4-seu-primeiro-mod-em-lua)
5. [Ache as classes e funções do jogo](#5-ache-as-classes-e-funções-do-jogo)
6. [Leia e altere o jogo](#6-leia-e-altere-o-jogo)
7. [Ganchos: reaja ao que acontece](#7-ganchos-reaja-ao-que-acontece)
8. [Tempo e threads](#8-tempo-e-threads)
9. [Receitas](#9-receitas)
10. [Mod em C++](#10-mod-em-c)
11. [Endereços e posições de memória](#11-endereços-e-posições-de-memória)
12. [Mudar as tabelas do jogo com um pak](#12-mudar-as-tabelas-do-jogo-com-um-pak)
13. [Limites e como trabalhar com cada um](#13-limites-e-como-trabalhar-com-cada-um)
14. [Desempenho](#14-desempenho)
15. [Quando algo dá errado](#15-quando-algo-dá-errado)
16. [Antes de levar à produção](#16-antes-de-levar-à-produção)
17. [Palavras usadas aqui](#17-palavras-usadas-aqui)

## 1. O que um mod de servidor consegue fazer

O mod roda **só no servidor**. Os jogadores não instalam nada, e por isso há coisas que ele não alcança.

| Dá para fazer | Não dá só com o servidor |
|---|---|
| comandos no chat | janelas, botões e menus novos |
| dar itens, XP e tecnologias | modelos, texturas e sons novos |
| criar Pals, teleportar, mandar avisos | itens ou Pals que o jogo do cliente não conhece |
| mudar regras: dano, captura, construção, raid | mudar a previsão que o cliente faz na tela |
| impedir ações do jogador | mudar teclas ou câmera |
| registrar o que acontece | |

O cliente mostra o que ele próprio calculou até o servidor corrigir. Se você muda uma regra só no servidor, o jogador
pode ver o valor antigo por um instante, ou um menu com o número original.

## 2. Escolha o tipo de mod

| | Lua | C++ | Pak de dados |
|---|---|---|---|
| Serve para | quase tudo: comandos, prêmios, eventos | impedir ações, contas muito frequentes, ler memória | mudar tabelas: baús, drops, níveis |
| Precisa compilar | não | sim | não, mas precisa empacotar |
| Um erro causa | uma linha no log, na maioria das vezes | **queda do servidor** | dados errados ou queda no boot |
| Quando o jogo atualiza | costuma continuar igual | recompilar se a lib mudar e conferir os endereços | **refazer sempre** |
| Fica em | `ue4ss/Mods/<nome>/Scripts/main.lua` | `ue4ss/Mods/<nome>/libs/main.so` | `Pal/Content/Paks/~mods/` |

**Comece por Lua.** Passe para C++ só quando precisar de algo que o Lua não faz. O caso típico é **cancelar** uma função
do jogo ([capítulo 7](#o-gancho-não-cancela)).

## 3. Prepare um servidor de teste

Função nova do jogo nunca vai direto para a produção. Uma chamada errada fecha o servidor na hora, com todos dentro.

1. Instale uma segunda cópia do servidor, em outra pasta, com o **mesmo build** da produção:

   ```bash
   steamcmd +force_install_dir /caminho/do/teste +login anonymous +app_update 2394010 validate +quit
   ```

2. Instale o UE4SS nela, com `scripts/instalar.sh /caminho/do/teste`, e confira com `scripts/verificar.sh`.
3. Inicie em outra porta, com `-port=8221`, por exemplo.
4. Para testar com dados reais, copie um **backup** do mundo para o teste. Nunca aponte o teste para o mundo da produção.

Sem jogador conectado, o servidor não carrega os Pals e quase nada acontece. O teste vazio mostra se o mod carrega e se as
funções existem; dano, captura e morte só se testam com alguém dentro do jogo.

## 4. Seu primeiro mod em Lua

O exemplo está em [`exemplos/OlaPalworld`](../exemplos/OlaPalworld/Scripts/main.lua). Ele responde a `!ola` e
`!jogadores` no chat.

**1. Copie a pasta para o servidor:**

```bash
cp -r exemplos/OlaPalworld /caminho/do/PalServer/Pal/Binaries/Linux/ue4ss/Mods/
```

```
ue4ss/Mods/
├── mods.txt
└── OlaPalworld/
    └── Scripts/
        ├── main.lua       sempre este nome: é por onde o mod começa
        └── outro.lua      opcional: use com require("outro")
```

**2. Ligue o mod** com uma linha no `mods.txt`:

```
OlaPalworld : 1
```

Também funciona criar um arquivo vazio `enabled.txt` dentro da pasta do mod. Use um dos dois, não ambos: com `enabled.txt`
o mod liga mesmo que o `mods.txt` diga `0`.

**3. Reinicie o servidor** e procure a linha `[OlaPalworld] carregado` em `ue4ss/UE4SS.log`.

**4. Entre no jogo** e digite `!ola` no chat.

A parte principal do mod é um gancho no chat:

```lua
RegisterHook("/Script/Pal.PalPlayerController:EnterChat_Receive", function(contexto, mensagem)
    local ok, erro = pcall(function()
        local texto = mensagem:get():ToString()   -- os parâmetros vêm embrulhados: :get() abre
        local pc = contexto:get()                 -- quem digitou (o PlayerController)
        -- ...
    end)
    if not ok then print("[MeuMod] ERRO: " .. tostring(erro) .. "\n") end
end)
```

Quatro hábitos desse exemplo valem para todo mod:

- **`pcall` em volta de cada gancho.** Um erro vira uma linha no log em vez de interromper o que vinha depois.
- **`:IsValid()` antes de usar um objeto.** O jogador pode ter saído no meio.
- **`!` no começo dos comandos.** O jogo captura `/` para os comandos dele.
- **Uma etiqueta no `print`**, como `[MeuMod]`, e `\n` no fim. Sem isso o log fica ilegível.

> Não altere o texto da mensagem dentro desse gancho. Fizemos isso para esconder comandos e o chat de todos parou.

## 5. Ache as classes e funções do jogo

O Palworld não tem documentação de mods. Você gera a sua a partir do servidor.

### Gere os arquivos com as classes

Use o mod pronto [`exemplos/ListarClasses`](../exemplos/ListarClasses/Scripts/main.lua), **só no servidor de teste**.
Um minuto depois de ligar ele grava `Mods/ListarClasses/classes.txt`, com as 2.088 classes do Palworld. É o mais simples de
pesquisar.

O UE4SS também tem geradores próprios. Chame num mod seu, dentro de `ExecuteInGameThread`:

| Função | Gera, em `ue4ss/` | Use para |
|---|---|---|
| `GenerateSDK()` | `CXXHeaderDump/`: 2.289 arquivos `.hpp`, 17 MB | ver structs, enums e a assinatura exata das funções |
| `GenerateLuaTypes()` | `Mods/shared/types/` | o editor completar os nomes ao escrever Lua |
| `DumpAllObjects()` | `UE4SS_ObjectDump.txt`: 68 MB no servidor vazio | achar Blueprints e objetos vivos |

O servidor para por até um segundo em cada uma. No `CXXHeaderDump`, quase tudo do jogo está em `Pal.hpp`, e os enums em
`Pal_enums.hpp`.

### Leia o arquivo

```
PalPlayerState : PlayerState
  0x06E0 IntProperty PvPItemCount
  fn GetInventoryData(ReturnValue:ObjectProperty)
```

A primeira linha é a classe e a classe mãe. Cada campo traz a posição, o tipo e o nome; cada `fn` é uma função, com os
parâmetros na ordem. O que a classe herda está na mãe: procure por ela também.

| No arquivo | Como usar |
|---|---|
| classe `PalPlayerState` | `FindFirstOf("PalPlayerState")` |
| função `EnterChat_Receive` de `PalPlayerController` | `/Script/Pal.PalPlayerController:EnterChat_Receive` |
| objeto padrão da classe `PalUtility` | `/Script/Pal.Default__PalUtility` |
| classe de Blueprint (no `UE4SS_ObjectDump.txt`) | caminho começando com `/Game/...`, terminando em `_C` |

Em C++ e em outros materiais os nomes têm uma letra na frente: `APalPlayerState` para atores, `UPalUtility` para os outros
objetos, `FPalDamageInfo` para structs. No Lua, tire essa letra.

### O nome da função já diz muito

| Final do nome | Onde roda | Cuidado |
|---|---|---|
| `_ToServer` | o cliente pede, o servidor executa | é onde se confere o que o jogador quer fazer |
| `_ToClient` | o servidor manda para **um** jogador | chame pelo controller ou pelo estado dele |
| `_ToAll` | o servidor manda para todos | |
| `_ServerInternal`, `_InServer` | só no servidor | algumas só funcionam no momento certo; teste antes |
| `_InClient`, `OnRep_...` | só no cliente | num servidor não faz nada |

Uma função existir não quer dizer que funcione. Na versão do servidor, parte das funções de depuração está **vazia**:
você chama, não dá erro e nada acontece ([capítulo 13](#funções-do-jogo)).

### Por onde começar

| Quero | Onde está |
|---|---|
| jogadores conectados | `PalGameStateInGame.PlayerArray` |
| nome, UID, inventário | `PalPlayerState` |
| mandar mensagem, saber se é admin | `PalPlayerController` |
| funções prontas do jogo | `PalUtility`, pelo objeto padrão |
| guildas | `PalUtility:GetGroupManager(mundo).GuildMap` |
| construções e baús | `PalMapObjectManager` |
| criar Pals e NPCs | `PalUtility:GetNPCManager(mundo)` |
| regras e limites do servidor | `PalUtility:GetGameSetting(mundo)` |

Várias funções do `PalUtility` pedem um "contexto de mundo". Passe o `PalGameStateInGame`.

## 6. Leia e altere o jogo

### Achar um objeto

| Função | Acha | Custo |
|---|---|---|
| `StaticFindObject("/Script/Pal.Default__PalUtility")` | um objeto pelo caminho exato | baixo |
| `FindFirstOf("PalGameStateInGame")` | o primeiro objeto da classe | **alto** |
| `FindAllOf("PalPlayerState")` | todos os objetos da classe | **alto** |

As duas últimas percorrem os objetos do jogo. Com 413 mil objetos, na produção, **cada busca levou cerca de 70 ms**, o tempo
de quatro quadros; num mundo vazio, com 157 mil, 13 a 16 ms. Procure uma vez, guarde e confira antes de usar:

```lua
local guardado = nil
local function estadoDoJogo()
    if not (guardado and guardado:IsValid()) then guardado = FindFirstOf("PalGameStateInGame") end
    return guardado and guardado:IsValid() and guardado or nil
end
```

Isso só vale para o que vive a partida inteira, como o estado do jogo e os gerenciadores. **Nunca guarde** jogador, Pal ou
construção: guarde o UID e procure de novo.

`FindAllOf` devolve `nil`, e não uma lista vazia, quando não acha nada.

> **Nome de campo errado não dá erro.** `objeto.CampoQueNaoExiste` devolve um objeto inválido, não `nil`. Se um valor sair no
> log como `TrivialObject: 0x...`, confira o nome em `classes.txt`.

### Ler e escrever

```lua
local n = ps.PvPItemCount                          -- número, booleano: direto
local nome = ps.PlayerNamePrivate:ToString()       -- texto e nome: ToString()
local uid = ps.PlayerUId.A                         -- struct: campo a campo
local lista = gs.PlayerArray                       -- lista: começa em 1
for i = 1, #lista do local item = lista[i] end
mapa:ForEach(function(chave, valor) local v = valor:get() end)

ps.PvPItemCount = 0                                -- escrever um campo simples
```

Escrever num campo muda a memória do servidor, mas o jogo não fica sabendo. O cliente pode continuar com o valor antigo,
e o jogo pode sobrescrever o seu. Se existir uma função que faz a mesma coisa, **prefira a função**.

### Chamar uma função

```lua
local util = StaticFindObject("/Script/Pal.Default__PalUtility")
util:SendSystemAnnounce(estadoDoJogo(), "Bem-vindos!")   -- objeto:Funcao(parametros)
```

| O jogo pede | Passe |
|---|---|
| `FString` | texto do Lua |
| `FName` | `FName("texto")` |
| `FVector`, `FRotator` | `{ X = 0, Y = 0, Z = 0 }`, `{ Pitch = 0, Yaw = 0, Roll = 0 }` |
| `FGuid` | `{ A = g.A, B = g.B, C = g.C, D = g.D }` |
| outra struct | uma tabela com os nomes dos campos |
| enum | o número |
| delegate opcional | `nil` |

> **Sempre copie a struct para uma tabela.** Passar direto a struct que você leu do jogo falha ou chega errada.

Um `FName` nunca é liberado da memória. Para textos que mudam sempre, como os que têm horário, use funções que recebem
`FString`.

## 7. Ganchos: reaja ao que acontece

```lua
RegisterHook("/Script/Pal.PalPlayerController:EnterChat_Receive",
    function(contexto, mensagem) end,    -- antes da função do jogo
    function(contexto, mensagem) end)    -- depois (opcional)
```

O primeiro parâmetro é o objeto dono da função; os outros são os parâmetros dela, na ordem. Todos precisam de `:get()`.

| Quero saber quando | Use |
|---|---|
| uma função do jogo roda | `RegisterHook` |
| um objeto é criado | `NotifyOnNewObject("/Script/Pal.PalPlayerCharacter", fn)` |
| um ator entra no mundo | `RegisterBeginPlayPostHook(fn)` |

### O gancho não cancela

`RegisterHook` avisa você, mas **a função do jogo roda do mesmo jeito**. Para mudar o resultado há quatro caminhos, do mais
simples ao mais trabalhoso:

| Caminho | Exemplo |
|---|---|
| mudar um parâmetro antes | zerar o dano no `FPalDamageInfo` |
| mudar o estado antes | tirar a permissão que a função vai conferir |
| desfazer depois | devolver o item, teleportar de volta |
| **cancelar de verdade** | [mod em C++](#cancelar-uma-função) |

O primeiro, para dano entre jogadores, usamos assim:

```lua
RegisterHook("/Script/Pal.PalPlayerController:DamageReactionComponent_ProcessDamage_ToServer_ToEnemyPlayer",
    function(contexto, info)
        local dano = info:get()
        dano.NativeDamageValue = math.floor(dano.NativeDamageValue / 2)
    end)
```

Mude **só um campo**: o `NativeDamageValue` e o `DamageRatePerCollision` multiplicam o dano, e mudar os dois conta em dobro. Com
`bApplyNativeDamageValue`, a taxa é ignorada. Com `bRedirectDamage`, só vale o `RedirectDamageValue`.

Só campos numéricos simples. Mudar texto ou lista dentro de um gancho já nos custou o chat e uma queda.

### Cuidados

- **A classe pode não existir ainda** quando o mod carrega. `RegisterHook` dá erro; tente de novo depois de alguns segundos.
- **`NotifyOnNewObject` avisa também das classes filhas**, e aceita um caminho errado sem reclamar. Confira a classe
  dentro da função.
- **O objeto acabou de nascer** nesse aviso: os campos podem estar vazios. Espere um pouco antes de ler.
- **Evite ganchos em Blueprint** (`/Game/...`). Deram quedas quando o objeto já tinha sido destruído. Procure a função
  nativa que o Blueprint chama.
- **Gancho em função frequente precisa ser leve.** Dano, tiro e movimento de item rodam muitas vezes por segundo.

## 8. Tempo e threads

O jogo inteiro roda numa thread principal, com teto de 60 quadros por segundo: **16,7 ms por quadro**. Tudo que o seu mod
faz sai desse tempo.

| Função | Roda em | Use para |
|---|---|---|
| `RegisterHook`, `NotifyOnNewObject` | thread do jogo | pode mexer no jogo |
| `ExecuteInGameThread(fn)` | thread do jogo, no próximo quadro | mexer no jogo a partir de um laço |
| `ExecuteInGameThreadWithDelay(ms, fn)` | thread do jogo | esperar uma vez |
| `LoopInGameThreadWithDelay(ms, fn)` | thread do jogo | repetir algo leve; pare com `CancelDelayedAction(id)` |
| `LoopAsync(ms, fn)` | outra thread | ler arquivo, contar tempo, **agendar** |

**Só mexa em objetos do jogo na thread do jogo.** O padrão para um laço é este:

```lua
LoopAsync(5000, function()
    ExecuteInGameThread(function()
        local ok, erro = pcall(cuidarDosJogadores)
        if not ok then print("[MeuMod] ERRO: " .. tostring(erro) .. "\n") end
    end)
    return false   -- false continua, true encerra
end)
```

- **O `LoopAsync` também segura o jogo.** Desde a [correção 10](correcoes.md), só um trecho de Lua roda por vez. Um laço
  pesado faz a thread do jogo esperar, mesmo rodando em outra.
- **Crie os laços quando o mod carrega**, no corpo do `main.lua`. Na versão antiga, um laço criado dentro de um gancho não
  rodava, e um criado com o servidor já em uso o derrubou 40 minutos depois.
- **Não coloque `ExecuteInGameThread` dentro de outro.** Na versão antiga do UE4SS o de dentro se perdia sem aviso. Nesta lib
  funcionou no teste, mas não há motivo para arriscar: se já está na thread do jogo, chame direto.
- **`ExecuteWithDelay` parou de disparar após cerca de uma hora** na versão do UE4SS que usávamos no início. Não repetimos o
  teste com esta lib. Em produção usamos uma fila própria: um único `LoopAsync` de 100 ms que olha quais tarefas venceram.
  As duas funções `...WithDelay` da tabela rodaram no nosso teste curto; não foram usadas por horas.

## 9. Receitas

As funções abaixo foram usadas em produção. `ps` é o `PalPlayerState`, `pc` o `PalPlayerController` e `gs` o
`PalGameStateInGame`. Tudo na thread do jogo.

### Listar os conectados

```lua
for i = 1, #gs.PlayerArray do
    local ps = gs.PlayerArray[i]
    if ps and ps:IsValid() then
        local pc = ps:GetPlayerController()
        print(ps.PlayerNamePrivate:ToString() .. "\n")
    end
end
```

Nos primeiros segundos depois do boot a lista vem vazia.

### UID do jogador

O nome muda; o UID não. Use-o para gravar qualquer coisa.

```lua
local function parte(v)
    v = math.tointeger(v or 0) or 0
    return string.format("%08X", v < 0 and v + 0x100000000 or v)
end
local function uid(ps)
    local g = ps.PlayerUId
    return parte(g.A) .. parte(g.B) .. parte(g.C) .. parte(g.D)
end
```

### Mensagens

| Quem vê | Como |
|---|---|
| um jogador, no canto da tela | `pc:SendLog_ToClient(2, 1, FName(texto), {})` |
| todos, no meio da tela | `gs:BroadcastServerNotice(texto)` |
| todos, no chat | `util:SendSystemAnnounce(gs, texto)` |

A mensagem para um jogador tem três regras: até uns **80 caracteres**, **sem emoji**, e só depois de o cliente carregar o
mundo. Confira com `ps.bIsCompleteLoadInitWorldPartition_InServer`.

### Dar um item

```lua
local inventario = ps:GetInventoryData()
if inventario and inventario:IsValid() then
    local r = inventario:AddItem_ServerInternal(FName("Wood"), 10, false, 0.0, true)   -- true: mostra o aviso
    local entregou = r == 0 or r == 1
end
```

**Confira o retorno.** Com o inventário cheio o item não entra e nenhum erro aparece: 0 e 1 são sucesso; 4, 6 e 16, falta de
espaço; 15, item que não existe. Os códigos dos itens estão na tabela `DT_ItemDataTable`.

### Teleportar

```lua
local comp = ps.SyncTeleportComp
if comp and comp:IsValid() and not comp:IsTeleporting() then
    local meio = math.rad(yaw) / 2
    comp:SyncTeleport({
        Location = { X = x, Y = y, Z = z },
        Rotation = { X = 0, Y = 0, Z = math.sin(meio), W = math.cos(meio) },
        bIsFadeInSkip = false,
        bIsFadeOutSkip = false,
        bIsPlaySyncTeleportStartSE = false,
    })
end
```

É o teleporte do próprio jogo: a tela de carregamento só some quando o destino está pronto. Com `K2_TeleportTo` o jogador
chegava antes do cenário e tinha um travamento grande. As distâncias são em centímetros.

**Faça o jogador descer da montaria antes.** Teleportar a montaria já derrubou o servidor.

### Criar um Pal selvagem

```lua
local npc = util:GetNPCManager(gs)
local pal = npc:SpawnNPCForServer({
    ControllerClass = npc.NPCAIControllerBaseClass,
    CharacterID = FName("SheepBall"),
    Level = 10,
    Location = { X = x, Y = y, Z = z },
    Yaw = 0.0,
}, nil)
```

Há jogador por perto? Só aí o Pal ganha corpo no mundo. Crie poucos por vez.

### Guardar dados entre reinícios

```lua
local pasta = debug.getinfo(1, "S").source:match("^@(.*)[/\\]Scripts[/\\]")   -- a pasta do seu mod
local f = io.open(pasta .. "/dados.txt", "a")
if f then f:write(linha, "\n"); f:close() end
```

Grave num arquivo temporário e troque com `os.rename`: se o servidor cair no meio, o arquivo antigo continua inteiro.

## 10. Mod em C++

O exemplo está em [`exemplos/OlaNativo`](../exemplos/OlaNativo/src/main.cpp). É um mod completo **só em C++**, sem nenhum
arquivo Lua:

| O que faz | Mostra como |
|---|---|
| lê `!ola` e `!jogadores` no chat | ler um texto que veio do jogador |
| responde só para quem digitou | chamar uma função do jogo |
| esconde o comando do chat dos outros | cancelar uma função |
| bloqueia a fuga de emergência do menu ESC, se você quiser | ligar um gancho pela configuração |
| lê o `config.ini` da pasta dele | configurar sem recompilar |
| compara um endereço fixo com a API | usar um endereço só no build certo |

**Lua ou C++?** Um mod C++ não precisa de Lua para nada, e os dois podem rodar juntos. O Lua é mais curto e mais seguro; o
C++ é o único que cancela.

### Compilar

Precisa só de **git** e **Docker**, como a lib:

```bash
MOD=exemplos/OlaNativo scripts/compilar.sh
```

O resultado sai em `saida/Mods/OlaNativo/`: o `libs/main.so` e o `config.ini`. A primeira vez demora, porque compila a base inteira; depois só o
seu mod é refeito.

Para criar o seu, copie a pasta do exemplo e troque `OlaNativo` pelo nome novo **nos dois arquivos**. O nome da pasta e o
do alvo no `CMakeLists.txt` têm de ser iguais. O seu mod pode ficar fora deste repositório: `MOD=` aceita qualquer caminho.

| Regra | Por quê |
|---|---|
| compile com este script | o mod usa a API da lib por dentro; outro compilador ou outra configuração dá queda |
| recompile quando a `libUE4SS.so` mudar | as classes dela podem ter mudado de tamanho |
| no Linux a pasta é `libs/main.so` | tutoriais de Windows mandam usar `dlls/main.dll`, que aqui não funciona |

### Instalar

```bash
cp -r saida/Mods/OlaNativo /caminho/do/PalServer/Pal/Binaries/Linux/ue4ss/Mods/
echo "OlaNativo : 1" >> /caminho/do/PalServer/Pal/Binaries/Linux/ue4ss/Mods/mods.txt
```

Com o servidor **parado**: trocar um `.so` em uso derruba o processo.

### A vida do mod

| Função | Quando | O que fazer nela |
|---|---|---|
| construtor | a lib carrega o mod | nome e versão; **nada do Unreal ainda** |
| `on_unreal_init` | o Unreal está pronto | achar funções e instalar ganchos |
| `on_lua_start` | cada mod Lua começa | registrar funções para o Lua (opcional) |
| `on_update` | repetidamente, em **outra thread** | nada que toque no jogo |
| destrutor | o mod sai | devolver os ganchos |

### Cancelar uma função

Toda função do jogo que o Lua enxerga (`UFunction`) guarda um ponteiro para o código nativo. Troque o ponteiro e o jogo
passa a chamar você:

```cpp
original = funcao->GetFuncPtr();
funcao->SetFuncPtr(&na_fuga);

void na_fuga(UObject* controle, FFrame& Stack, void* RESULT_DECL)
{
    if (Stack.Code() == nullptr) return;       // não chamou a original: cancelou
    original(controle, Stack, RESULT_DECL);
}
```

`Stack.Code()` diz de onde veio a chamada:

| `Stack.Code()` | Quem chamou | Parâmetros |
|---|---|---|
| nulo | a rede ou o `ProcessEvent` | prontos em `Stack.Locals()` |
| não nulo | um Blueprint | ainda no bytecode; lidos com `Stack.Step(...)` |

No segundo caso não dá para simplesmente voltar: os parâmetros precisam ser consumidos, senão o Blueprint continua a
execução no lugar errado. Se só quer ler, guarde `Stack.Code()`, leia com `Step` e devolva o valor antes de chamar a
original.

Limites da técnica:

- Só pega o que passa pela `UFunction`. Se o próprio C++ do jogo chama a função direto, o seu gancho não vê. Pedidos do
  jogador (`_ToServer`) sempre passam.
- Cada função deve ter **um só dono**. Dois mods trocando o mesmo ponteiro funcionam até um deles sair.
- Função que devolve valor: preencha `RESULT_DECL` antes de cancelar.

### Ler um parâmetro

Não escreva a posição à mão. Pergunte uma vez, no `on_unreal_init`:

```cpp
FProperty* p = funcao->GetPropertyByNameInChain(STR("Info"));
int32_t posicao = p ? p->GetOffset_Internal() : -1;
if (posicao < 0) { /* registre e NÃO instale o gancho */ }

// dentro do gancho
auto* info = Stack.Locals() + posicao;
```

Assim o mod sobrevive a uma atualização que mude a posição, e se desliga sozinho quando o campo some.

### Chamar uma função do jogo

Monte os parâmetros num espaço zerado, cada um na sua posição, e chame `ProcessEvent`. É assim que o exemplo responde ao
jogador:

```cpp
alignas(16) uint8_t parametros[256]{};
parametros[posicao_prioridade] = 2;
parametros[posicao_categoria] = 1;
campo<FName>(parametros, posicao_texto) = FName(texto.c_str(), FNAME_Add);
controle->ProcessEvent(funcao_avisar, parametros);
```

Confira na partida que o espaço basta: `funcao->GetStructureSize() <= 256`.

**Função com versão no Blueprint:** se `/Script/Pal...` declara a função e uma classe `BP_..._C` a refaz, chamar a da classe
de base roda a versão vazia: nada acontece e nenhum erro aparece. Pegue a do próprio objeto antes de chamar:

```cpp
if (funcao->HasAnyFunctionFlags(FUNC_BlueprintEvent))
    if (UFunction* dele = objeto->GetFunctionByNameInChain(funcao->GetNamePrivate())) funcao = dele;
```

E confira o resultado no jogo: a função ter sido chamada não quer dizer que fez efeito.

### Conversar com o Lua (opcional)

Se você já tem mods Lua, o C++ pode oferecer funções a eles. Registre em `on_lua_start`:

```cpp
static int LuaSomar(const LuaMadeSimple::Lua& lua)
{
    lua.set_integer(lua.get_integer() + 1);
    return 1;                                  // quantos valores devolve
}

auto on_lua_start(StringViewType, LuaMadeSimple::Lua& lua, LuaMadeSimple::Lua&, LuaMadeSimple::Lua&,
                  LuaMadeSimple::Lua*) -> void override
{
    lua.register_function("MeuMod_Somar", &LuaSomar);
}
```

Do C++ para o Lua, guarde os acontecimentos numa fila com trava (`std::mutex`) e deixe o Lua buscar de tempos em tempos.
Não chame o Lua de dentro de um gancho nativo.

### Não existe `pcall`

Um ponteiro errado em C++ encerra o servidor, e `try/catch` **não** segura isso. As regras que usamos:

1. **Confira todo ponteiro lido de um campo** antes de usar. O objeto pode ter sido destruído:

   ```cpp
   bool vivo(UObject* o)
   {
       if (!o) return false;
       int32_t i = o->GetInternalIndex();
       if (i < 0 || i >= FUObjectArray::GetNumElements()) return false;
       FUObjectItem* item = FUObjectArray::IndexToObject(i);
       return item && item->GetUObject() == o && FUObjectArray::IsValid(item, false);
   }
   ```

2. **Não guarde objetos do jogo** entre uma chamada e outra. Guarde o UID. Não peça um número de série para o objeto:
   `FUObjectArray::AllocateSerialNumber` **derruba o servidor** nesta versão, e com ela tudo o que a chama. Para saber se
   ainda é o mesmo objeto, confira o lugar na lista (como no `vivo()` acima) e o nome: outro objeto no mesmo lugar tem outro nome.
3. **`try/catch` em volta do seu código**, para as exceções do C++. Uma que escape para o jogo também derruba, e uma que
   atravesse de um `.so` para outro também: trate dentro do mod que a lançou.
4. **Faltou um campo ou função? O gancho não é instalado**, e o log diz qual foi.
5. **Uma chave para desligar** cada gancho sem recompilar.

## 11. Endereços e posições de memória

São duas coisas diferentes:

| | Endereço | Posição (offset) |
|---|---|---|
| O que é | onde uma função ou dado global está no executável | distância de um campo até o começo do objeto |
| Exemplo | `GUObjectArray` = `0xc308238` | `UObject::NamePrivate` = `+0x18` |
| Muda | a **cada** atualização do jogo | só quando a classe muda |
| Lista | [enderecos.md](enderecos.md) | [layout-memoria.md](layout-memoria.md) |

### Qual caminho usar

Do mais resistente ao mais frágil. Desça só quando o de cima não servir:

1. **Nome**, pelo Lua: `ps.PvPItemCount`. O UE4SS acha a posição para você.
2. **Nome**, pelo C++: `GetPropertyByNameInChain` e `StaticFindObject`.
3. **Posição fixa**: campos que o jogo não expõe por nome.
4. **Endereço fixo**: funções internas, sem `UFunction`.

As posições mudam de verdade: `bIsCompleteLoadInitWorldPartition_InServer`, do `PalPlayerState`, estava em `0x788` na 1.0.5 e
está em `0x798` na 1.1.1. Um mod com o número antigo escrito à mão leria outro campo, sem erro nenhum.

### Ver a posição de um campo pelo Lua

```lua
local classe = StaticFindObject("/Script/Pal.PalPlayerController")
classe:ForEachProperty(function(p)
    print(string.format("0x%X  %s\n", p:GetOffset_Internal(), p:GetFName():ToString()))
end)
print(string.format("objeto em 0x%X\n", gs:GetAddress()))
```

`ForEachProperty` mostra só os campos da própria classe. Os da classe mãe estão em `classe:GetSuperStruct()`.

### Ler um endereço pelo C++

O executável é carregado sempre no mesmo lugar (não é PIE), então o endereço vale direto, sem somar nada:

```cpp
constexpr uintptr_t GUOBJECTARRAY = 0xc308238;   // só no build 27406539
int quantos = *reinterpret_cast<const int32_t*>(GUOBJECTARRAY + 0x24);
```

O exemplo faz essa leitura e compara com a API do UE4SS. No nosso teste os dois deram o mesmo número, 157.183 objetos.

> **Confira a versão antes de usar um endereço fixo.** Num build diferente ele aponta para outra coisa, e o erro pode
> aparecer só horas depois. Compare os primeiros bytes da função com os que você conhece e desligue o recurso se forem
> diferentes.

### Achar uma função interna

O executável vem sem nomes, mas dá para recuperar muitos:

| Pista | Como usar |
|---|---|
| **tabelas do Unreal** | para cada `UFunction` nativa há um par "nome, endereço" dentro do executável. Na 1.0.5 tiramos 39 mil nomes daí. O endereço é o da casca `execNome`; a função de verdade costuma ser a última que ela chama |
| **vtables** | o começo de cada objeto aponta para a tabela de funções virtuais da classe. Diz a classe com certeza; a função, só pela posição |
| **textos** | mensagens de log citam `Classe::Função`. Ache o texto e veja quem o usa; pode ser quem chama, e não a própria função |
| **versão anterior** | [`comparar-enderecos.py`](atualizar-palworld.md) leva um endereço conhecido de uma versão para outra |

```bash
objdump -d -M intel --start-address=0x7d2c050 --stop-address=0x7d2c150 PalServer-Linux-Shipping
```

**Desviar uma função interna** exige uma biblioteca que reescreva o começo dela na memória; usamos a
[funchook](https://github.com/kubo/funchook). É o recurso mais frágil de todos. Só o usamos numa função que não tinha
`UFunction`, com conferência dos bytes na partida e um plano B em Lua.

## 12. Mudar as tabelas do jogo com um pak

Drops, baús e receitas ficam em `DataTables`. Pelo Lua não dá para editar com segurança. Há dois caminhos:

- **Mod em C++, na memória**: percorra `UDataTable::GetRowMap()` e troque o valor no lugar, sem criar nem apagar linhas. Não
  precisa de pak, não se refaz a cada atualização e dá para voltar ao original sem reiniciar, se você guardar os valores de
  antes. Assim o [alado-progresso](https://github.com/grolandao/alado-progresso) tira as esferas dos baús: o jogo lê a tabela
  na hora em que o baú nasce.
- **Arquivo `.pak`** com a tabela alterada, só no servidor, como abaixo.

Nos dois, **confira o resultado no jogo**, não só a tabela: nem tudo é lido dela na hora. Mudar as bases por nível, por
exemplo, não funcionou para nós.

1. **Extraia** a tabela do pak do jogo com o [repak](https://github.com/trumank/repak):

   ```bash
   repak unpack -o extraido -i 'Pal/Content/Pal/DataTable/*/*' Pal/Content/Paks/Pal-LinuxServer.pak
   ```

2. **Altere os valores** nos arquivos `.uasset` e `.uexp`. Trocar um número por outro, sem mudar o tamanho do arquivo, é o
   mais seguro.
3. **Empacote**, mantendo o mesmo caminho de pastas do original. O nome precisa terminar em `_P`, que dá prioridade:

   ```bash
   cd alterado && repak pack --version V11 --mount-point ../../../ . ../MeuMod_P.pak
   ```

4. **Copie** para `Pal/Content/Paks/~mods/` com o servidor parado.

| Limite | O que fazer |
|---|---|
| o cliente tem a tabela original | menus podem mostrar o número antigo; o servidor aplica o novo |
| toda atualização muda as tabelas | extraia de novo e refaça o pak; o antigo apagaria as novidades |
| dois paks com a mesma tabela | só um vale; junte num só |

Trocar modelo, textura ou som é mod de **cliente**: cada jogador precisa instalar. Está fora deste guia.

## 13. Limites e como trabalhar com cada um

### Lua e objetos

| Limite | O que acontece | Faça assim |
|---|---|---|
| objeto destruído | queda, e o `pcall` nem sempre segura | `IsValid()` logo antes de usar; não guarde objetos |
| chamar função em jogador que está saindo | erro que escapa do `pcall` | confira o controller, não só o estado |
| laço que chama funções em atores | quedas esporádicas | use ganchos; no laço, só leia campos |
| aumentar uma lista (`lista[#lista + 1] = x`) | o servidor já caiu com isso | altere só itens que existem, ou use a função do jogo |
| lista de structs (pontos de atributo, chefes vencidos) | valores errados ou queda | procure a função que devolve um item por vez |
| `FindFirstOf("World")` | pode devolver um mundo secundário | use `gs:GetWorld()` |
| cada mod tem o próprio Lua | um não vê as variáveis do outro | troque dados por arquivo ou por funções em C++ |
| `require` guarda o arquivo na memória | a mudança não aparece | reinicie, ou `package.loaded["x"] = nil` antes do `require` |
| emoji em aviso | some ou aparece como quadrado | texto simples; acentos funcionam |

### Funções do jogo

| Função | Problema |
|---|---|
| `SpawnCharacterForCutscene` | **derruba o servidor** |
| `FUObjectArray::AllocateSerialNumber` (C++) | **derruba o servidor**; veja [Não existe `pcall`](#não-existe-pcall) |
| `DisposeSelf_ServerInternal` em construção | deixa um objeto órfão; **o servidor cai depois** |
| `BeginDeferredActorSpawnFromClass` com posição vazia | **derruba o servidor** |
| `SendScreenLogToClient`, `RequestSpawnMonsterForPlayer` | vazias nesta versão: não fazem nada |
| cores e formatação no chat | o cliente mostra o código como texto |

### Servidor

| Limite | Faça assim |
|---|---|
| mudar `PalWorldSettings.ini` com o servidor ligado | o jogo regrava o arquivo ao fechar e a mudança some; edite com ele parado |
| apagar só o arquivo do jogador em `Players/` | ele não consegue mais entrar; o `Level.sav` também guarda o personagem |
| mexer no mundo salvo | só com o servidor parado e um backup feito antes |
| recarregar mods com jogadores dentro | ganchos e laços antigos podem ficar; reinicie |
| DLL de Windows | não funciona; peça a versão em Lua ou compile para Linux |

## 14. Desempenho

Um quadro tem 16,7 ms, divididos com o jogo. Medido em produção, com 413 mil objetos no mundo:

| Operação | Custo |
|---|---|
| ler `PlayerArray` | 0,04 ms |
| percorrer 21 guildas (`GuildMap`) | 0,16 ms |
| percorrer 4.300 construções com função (baús, ranchos) | 14 ms |
| percorrer 10 mil construções | 32 ms |
| **`FindAllOf` ou `FindFirstOf`** | **70 ms** |

Esses números são de antes das correções de desempenho desta lib e mudam com o tamanho do mundo. Servem para comparar uma
operação com a outra.

Num servidor de teste com o mundo da produção, trocar as buscas em laço por `PlayerArray` e guardar os gerenciadores levou o
FPS de cerca de **54 para 59**. Regras que seguimos desde então:

1. Reaja a ganchos em vez de perguntar de tempos em tempos.
2. Se precisar de laço, intervalo de segundos e pouco trabalho por volta.
3. Divida o trabalho grande: 50 itens por segundo em vez de 5 mil de uma vez.
4. Grave em disco só quando algo mudou.
5. Meça antes e depois, **com o mesmo número de jogadores**:

```lua
local t = os.clock()
minhaFuncao()
print(string.format("[MeuMod] %.2f ms\n", (os.clock() - t) * 1000))
```

O FPS do servidor sai na API REST do jogo, em `/v1/api/metrics`, no campo `serverfps`.

## 15. Quando algo dá errado

| Sintoma | Causa provável |
|---|---|
| nada do mod no log | nome diferente no `mods.txt`, ou falta `Scripts/main.lua` |
| `attempt to index a nil value` | variável vazia ou `FindAllOf` sem resultado |
| `TrivialObject: 0x...` no lugar do valor | o campo não existe nessa classe |
| o gancho nunca dispara | a função não é a usada nesse caso; ponha um `print` nas parecidas e refaça a ação no jogo |
| o gancho dá erro no carregamento | a classe ainda não existe; tente de novo em alguns segundos |
| a mensagem não aparece | o cliente ainda carregava, ou o texto é longo demais |
| o valor muda e volta | o jogo sobrescreve; use a função do jogo |
| `undefined symbol` ao carregar o `.so` | o mod foi compilado contra outra versão da lib |
| cai logo após atualizar o Palworld | endereços antigos; veja [atualizar-palworld.md](atualizar-palworld.md) |

Quando o servidor cai, o console mostra `[alado] sinal` com a pilha. Veja
[como ler](atualizar-palworld.md#se-o-servidor-cair).

**Para achar o culpado**, desligue todos os mods no `mods.txt` e religue pela metade: em poucas partidas sobra um. Depois
faça o mesmo com os ganchos dele.

## 16. Antes de levar à produção

- [ ] Rodou no servidor de teste, no mesmo build.
- [ ] Alguém entrou e usou de verdade, não só carregou.
- [ ] Rodou algumas horas. Várias das quedas deste guia só apareceram depois de 40 minutos ou mais.
- [ ] Jogador saindo no meio da ação não dá erro.
- [ ] Nenhum `FindAllOf` ou `FindFirstOf` em laço ou gancho frequente.
- [ ] O log não enche: nada de `print` a cada golpe ou quadro.
- [ ] Os comandos de admin conferem o **UID** de quem digitou.
- [ ] Você sabe desligar o mod e tem um backup do mundo.

**Sobre os comandos de admin:** compare com uma lista de UIDs sua. Não confie só na senha de admin do jogo: senha vaza.

**Se for publicar**, diga a versão do Palworld e o build testados e confira se não ficou nenhuma senha, IP ou UID de
jogador nos arquivos.

## 17. Palavras usadas aqui

| Palavra | O que é |
|---|---|
| `UObject` | qualquer objeto do Unreal |
| ator (`AActor`) | objeto que existe no mundo: jogador, Pal, construção |
| `PlayerController` | a conexão do jogador; existe enquanto ele está dentro |
| `PlayerState` | os dados do jogador: nome, UID, inventário |
| `PlayerCharacter` | o corpo dele no mundo; troca quando morre |
| `GameState` | o estado do mundo, um só por servidor |
| `UFunction` | função que o Unreal conhece pelo nome; é a que o Lua enxerga |
| gancho (hook) | código seu que roda junto com uma função do jogo |
| `FName`, `FString` | nome interno, guardado para sempre; e texto comum |
| Blueprint | lógica do jogo feita no editor do Unreal, fora do C++ |
| `DataTable` | tabela de dados do jogo |
| pak | pacote com os arquivos do jogo |
| vtable | tabela com os endereços das funções virtuais de uma classe |
| UID | o identificador fixo de um jogador |

Referência completa das funções Lua: a pasta
[`docs/lua-api`](https://github.com/XarminaEu/ue4ss-linux/tree/linux-native/docs/lua-api) da base.
