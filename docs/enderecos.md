# Endereços do executável

O que está em [`config/UE4SS_Addresses.ini`](../config/UE4SS_Addresses.ini), para que serve cada um e como achar de novo.

> **Só para o Palworld 1.1.1, servidor dedicado Linux, build Steam 27406539.** Um endereço errado não dá aviso: o
> servidor cai.

## Qual executável

| | |
|---|---|
| Arquivo | `Pal/Binaries/Linux/PalServer-Linux-Shipping` |
| Aplicativo na Steam | 2394010 (Palworld Dedicated Server) |
| Build da Steam | `27406539` |
| Tamanho | 198.264.280 bytes |
| Build ID (ELF) | `42fe9570d6b0c61a` |
| SHA-256 | `0ff59e0565e230a499a08d362c54473b1395013898ddb7e18263d193dfc8bdc5` |

`scripts/verificar.sh /caminho/do/PalServer` faz essa conferência.

## Por que endereços fixos funcionam

O executável é do tipo `EXEC` (não é PIE): o sistema sempre o carrega no mesmo lugar, e cada função fica no mesmo
endereço em toda partida e em toda máquina. Ele também vem sem símbolos, então não dá para pedir as funções pelo nome.

## Endereços da 1.1.1

### Dados globais

| Chave | Endereço | O que é | Para que o UE4SS usa |
|---|---|---|---|
| `GUObjectArray` | `0xc308238` | lista de todos os objetos vivos do jogo | `FindAllOf`, `FindFirstOf`, `StaticFindObject` |
| `GMalloc` | `0xc232c78` | ponteiro para o alocador de memória do jogo | criar textos e arrays que o jogo consiga liberar |
| `GNatives` | `0xc306a60` | tabela com as instruções do Blueprint | interpretar funções de Blueprint nos ganchos |

### Funções

| Chave | Endereço | O que faz | Para que o UE4SS usa |
|---|---|---|---|
| `FName::ToString`, `FNameToString` | `0x7b232f0` | converte um nome interno em texto | ler o nome de qualquer objeto |
| `FName::FName`, `FNameConstructor` | `0x7b21e70` | cria um nome interno a partir de um texto | `FName("...")` no Lua, busca por nome |
| `StaticConstructObject_Internal`, `StaticConstructObject` | `0x7d663e0` | cria um objeto | `NotifyOnNewObject`, `StaticConstructObject` |
| `UObject::ProcessEvent` | `0x7d2c050` | executa uma `UFunction` | chamar funções do jogo e receber ganchos |
| `UObject::ProcessInternal` | `0x7d2b340` | executa uma função de Blueprint | `RegisterHook` em Blueprint |
| `UObject::ProcessLocalScriptFunction` | `0x7d2b460` | executa Blueprint chamado por Blueprint | `RegisterHook` em Blueprint |

### Funções virtuais (correção 11)

| Chave | Endereço | Posição na vtable | O que faz |
|---|---|---|---|
| `UEngine::Tick` | `0xa573670` | `+0x300` (índice 96) | roda uma vez por quadro; é por ela que o `ExecuteInGameThread` trabalha |

O UE4SS calcula essas pela vtable do objeto. Para o `UEngine` a conta dá uma posição a menos no Linux, por isso o
endereço vai no arquivo. Estas chaves também são aceitas, mas não foram necessárias: `UEngine::LoadMap`,
`AGameModeBase::InitGameState`, `AActor::BeginPlay`, `AActor::EndPlay` e `AActor::Tick`.

### Por que há nomes repetidos

O arquivo é lido por dois trechos de código. O nosso (correção 2) procura `Classe::Função`; o do porte original procura
nomes sem `::`, só na seção `[Addresses]`. Manter os dois garante o mesmo valor nos dois caminhos.

## Histórico

| Chave | 1.0.5 (build 25247047) | 1.1.0 (build 27199143) | 1.1.1 (build 27406539) |
|---|---|---|---|
| `GUObjectArray` | `0xc154c78` | `0xc308238` | `0xc308238` |
| `GMalloc` | `0xc07f6a8` | `0xc232c78` | `0xc232c78` |
| `GNatives` | `0xc1534a0` | `0xc306a60` | `0xc306a60` |
| `FName::ToString` | `0x79774c0` | `0x7b232f0` | `0x7b232f0` |
| `FName::FName` | `0x7976040` | `0x7b21e70` | `0x7b21e70` |
| `StaticConstructObject_Internal` | `0x7bba630` | `0x7d663e0` | `0x7d663e0` |
| `UObject::ProcessEvent` | `0x7b802a0` | `0x7d2c050` | `0x7d2c050` |
| `UObject::ProcessInternal` | `0x7b7f590` | `0x7d2b340` | `0x7d2b340` |
| `UObject::ProcessLocalScriptFunction` | `0x7b7f6b0` | `0x7d2b460` | `0x7d2b460` |
| `UEngine::Tick` | `0xa3c8800` | `0xa573660` | **`0xa573670`** |

Da 1.1.0 para a 1.1.1 só o `UEngine::Tick` mudou, e só 16 bytes. Era o bastante para o servidor não funcionar.

## Como achar cada um

O caminho normal é o [`comparar-enderecos.py`](atualizar-palworld.md), que faz isso sozinho a partir de uma versão
conhecida. À mão, num desmontador:

| Chave | Como |
|---|---|
| `UObject::ProcessEvent` | está na posição `+0x268` da vtable de quase todo objeto (5.574 vtables na 1.1.1) |
| `UEngine::Tick` | está na posição `+0x300` da vtable do `UGameEngine`; é chamada a cada quadro, com o tempo desde o último |
| `GNatives` | dentro de `ProcessLocalScriptFunction`, a tabela usada em `call [reg*8 + GNatives]` |
| `GUObjectArray`, `GMalloc`, `FName`, `StaticConstructObject` | padrões de bytes do [patternsleuth](https://github.com/trumank/patternsleuth), ou comparação com a versão anterior |
