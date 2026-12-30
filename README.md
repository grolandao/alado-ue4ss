# alado-ue4ss

UE4SS para o **servidor dedicado de Palworld no Linux**, com os endereços certos, 16 correções e a lib já compilada.

> **English:** UE4SS build for the **Palworld dedicated server on Linux** (v1.1.1, Steam build 27406539). It is based on
> [XarminaEu/ue4ss-linux](https://github.com/XarminaEu/ue4ss-linux), a native port of
> [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS), plus 16 fixes: Linux ABI issues, Lua thread safety, clean shutdown
> and lower CPU use. It needs only glibc 2.26 or newer. The verified addresses and memory layout are in [`config/`](config)
> and [`docs/`](docs), with a [modding guide](docs/guia-de-mods.md) and sample mods. It ran in production on the Domínio Alado server. Documentation is in Portuguese.

<!-- separa as duas citações -->

> 📘 **[Guia de mods](docs/guia-de-mods.md):** como criar, compilar e testar mods para o Palworld, com exemplos prontos,
> endereços e os limites que já descobrimos.
>
> 🤖 **Usa um assistente de código?** O [`AGENTS.md`](AGENTS.md) dá a ele o contexto do projeto (em inglês).

**Conteúdo:** [**Guia de mods**](docs/guia-de-mods.md) · [Compatibilidade](#compatibilidade) · [Base e créditos](#base-e-créditos) · [O que muda](#o-que-muda-em-relação-à-base) ·
[Instalar](#instalar) · [Mods](#mods) · [Compilar](#compilar) · [Endereços](#endereços-e-layout) · [Ganchos](#ganchos) ·
[Atualizações do jogo](#quando-o-palworld-atualizar) · [Problemas comuns](#problemas-comuns) · [Licença](#licença)

## O que é

O [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) carrega mods em Lua e C++ em jogos da Unreal Engine. Ele foi feito para
Windows. Este repositório tem o que falta para ele rodar de forma estável no servidor de Palworld para Linux, e foi a
versão usada em produção no servidor **Domínio Alado**.

| Você quer | Vá para |
| --- | --- |
| Rodar mods Lua ou C++ no seu servidor Linux | [Instalar](#instalar) |
| **Criar os seus mods** | [**Guia de mods**](docs/guia-de-mods.md) |
| Conferir ou mudar o código | [Compilar](#compilar) |
| Endereços e posições de memória do Palworld | [Endereços e layout](#endereços-e-layout) |

## Compatibilidade

| | |
| --- | --- |
| Jogo | **Palworld 1.1.1**, servidor dedicado (aplicativo 2394010 da Steam) |
| Build da Steam | **27406539** |
| Sistema | Linux x86_64 com glibc 2.26 ou mais nova (Ubuntu 18.04+, Debian 10+, AlmaLinux 8+) |
| Engine | Unreal Engine 5.1 |
| Não serve para | cliente do jogo, servidor de Windows, outros jogos, outra versão do Palworld |

> ⚠️ **Os endereços valem só para esse build.** Em qualquer outro, o servidor cai. `scripts/verificar.sh` confere o seu.
> O jogo mudou? Veja [Quando o Palworld atualizar](#quando-o-palworld-atualizar).

## Base e créditos

| Projeto | O que é |
| --- | --- |
| [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS), da UE4SS-RE | o original, para Windows |
| [RE-UE4SS-Linux](https://github.com/calebm02/RE-UE4SS-Linux), de calebm02 | o primeiro porte para Linux |
| [ue4ss-linux](https://github.com/XarminaEu/ue4ss-linux), de Robin Oliver Lucas ([rl-dev.de](https://rl-dev.de)) | **a base direta**, no commit [`e87756a`](https://github.com/XarminaEu/ue4ss-linux/commit/e87756a8dcbd189b7728f6f0ebcb380915b5d4a1) |

O código deles não está copiado aqui: o script de compilação baixa do repositório original e aplica os nossos patches.
Detalhes em [CREDITOS.md](CREDITOS.md).

## O que muda em relação à base

| Nº | Correção | Sem ela |
| --- | --- | --- |
| 1 | Exceções C++ no runtime certo | o servidor aborta no boot |
| 2 | Endereços lidos de um arquivo | cai ao iniciar os mods |
| 3 | Posições da vtable no Linux | cai no alocador de memória |
| 4 | Ponteiro para método de 16 bytes | funções chamadas com o objeto errado |
| 5 | Construtor de `FName` | cai ao criar um nome |
| 6 | Acentos nos textos do Lua | "ã" vira lixo no jogo |
| 7 | Inicialização completa | `RegisterHook` não acha funções |
| 8 | Layout de `FProperty` | arrays com lixo e divisão por zero |
| 9 | Diagnóstico de quedas | cai sem dizer onde |
| 10 | Uma trava para o Lua | quedas aleatórias |
| 11 | Funções virtuais pelo arquivo | `EngineTick` na função errada |
| 12 | Tipos de propriedade antes dos mods | centenas de erros no boot |
| 13 | Lua parado ao desligar | cai no desligamento |
| 14 | API do Unreal para mods C++ | mods C++ não carregam |
| 15 | Menos CPU | servidor ocioso: 17,3% da thread do jogo no UE4SS, contra **7,9%** |
| 16 | Gerador de SDK | `GenerateSDK()` derruba o servidor |

A causa e a solução de cada uma, com os testes, estão em [docs/correcoes.md](docs/correcoes.md).

## Instalar

**1. Pare o servidor e faça um backup do mundo** (`Pal/Saved`).

**2. Baixe o pacote pronto** da página de [**Releases**](https://github.com/grolandao/alado-ue4ss/releases/latest). Ele já
traz a lib compilada, as configurações, os scripts, a documentação e os mods de exemplo:

```bash
curl -LO https://github.com/grolandao/alado-ue4ss/releases/download/v1.0.0/alado-ue4ss-1.0.0.tar.gz
tar xzf alado-ue4ss-1.0.0.tar.gz
cd alado-ue4ss-1.0.0
(cd saida && sha256sum -c ../SHA256SUMS)
```

Prefere compilar? Clone o repositório e veja [Compilar](#compilar).

**3. Instale.** O caminho é a pasta que tem o `PalServer.sh`:

```bash
scripts/instalar.sh /caminho/do/PalServer
```

O script confere a versão do jogo, não deixa instalar com o servidor ligado, guarda a versão anterior e copia:

| Arquivo, em `Pal/Binaries/Linux/ue4ss/` | O que é |
| --- | --- |
| `libUE4SS.so` | o UE4SS |
| `UE4SS_Addresses.ini` | [endereços](docs/enderecos.md) do executável |
| `MemberVariableLayout.ini` | [posições](docs/layout-memoria.md) dos campos na memória |
| `UE4SS-settings.ini` | [configuração](docs/configuracao.md) |
| `Mods/` | seus mods |

**4. Inicie com a lib pré-carregada:**

```bash
cd /caminho/do/PalServer
LD_PRELOAD="$PWD/Pal/Binaries/Linux/ue4ss/libUE4SS.so" \
  ./Pal/Binaries/Linux/PalServer-Linux-Shipping Pal -useperfthreads -NoAsyncLoadingThread -UseMultithreadForDS
```

**5. Confira.** O console mostra os endereços lidos e linhas com a marca `[alado]`; o log fica em `ue4ss/UE4SS.log`.
Para conferir os arquivos instalados:

```bash
scripts/verificar.sh /caminho/do/PalServer
```

**Para desinstalar**, inicie o servidor sem o `LD_PRELOAD`. Para voltar à versão anterior, copie de volta os arquivos de
`ue4ss/anterior-<data>/`.

## Mods

```
Pal/Binaries/Linux/ue4ss/Mods/
├── mods.txt                    lista: "MeuMod : 1" liga, "MeuMod : 0" desliga
├── MeuMod/Scripts/main.lua     mod em Lua
└── OutroMod/libs/main.so       mod em C++, compilado para Linux
```

- **DLL de Windows não funciona.** O mod precisa ser em Lua ou ter um `.so` para Linux.
- Muitos mods Lua usam a biblioteca `UEHelpers`. Ela vem da base: copie
  [`assets/Mods/shared`](https://github.com/XarminaEu/ue4ss-linux/tree/linux-native/assets/Mods/shared) para `Mods/shared`.

**Quer criar um?** O [guia de mods](docs/guia-de-mods.md) vai do primeiro comando no chat até um mod em C++, com receitas
prontas, endereços e os limites que já encontramos. Os exemplos estão em [`exemplos/`](exemplos).

Os cuidados mais importantes:

| Cuidado | Por quê |
| --- | --- |
| `LoopAsync` só para agendar; o trabalho vai em `ExecuteInGameThread` | ele segura a thread do jogo enquanto roda (correção 10) |
| Confira `obj:IsValid()` antes de ler um objeto | objeto destruído derruba o servidor |
| Evite `FindAllOf` e `FindFirstOf` em laços ou ganchos frequentes | cada busca custou cerca de 70 ms no nosso mundo |
| Evite `RegisterHook` em funções de Blueprint (`/Game/...`) | foi causa de quedas quando o objeto já tinha sido destruído |

## Compilar

Precisa só de **git** e **Docker**, com uns 5 GB livres. O compilador fica dentro da imagem.

```bash
scripts/compilar.sh
```

| Etapa | O que o script faz | Por quê |
| --- | --- | --- |
| 1. Fonte | baixa a base num commit fixo | a mesma fonte hoje e daqui a um ano |
| 2. Patches | aplica `patches/*.patch` em ordem | cada correção fica separada e comentada |
| 3. Imagem | monta o compilador: AlmaLinux 8, GCC 14 e Rust, em versões fixas | AlmaLinux 8 tem glibc antiga, então a lib roda em quase todo Linux |
| 4. Compilação | gera a versão `Shipping`, sem interface gráfica nem teclado | um servidor não tem tela, e assim não depende da libX11 |
| 5. Ligação | põe o runtime de C++ dentro da lib e isola os símbolos dela | correções 1 e 14 |
| 6. Resultado | grava `saida/libUE4SS.so`, mostra as dependências e o SHA-256 | para comparar com o publicado |

| Opção | Efeito |
| --- | --- |
| `MOD=exemplos/OlaNativo` | compila um [mod em C++](docs/guia-de-mods.md#10-mod-em-c) em vez da lib |
| `JOBS=4` | compila menos arquivos ao mesmo tempo; use se faltar memória |
| `SIMBOLOS=1` | gera também `libUE4SS-simbolos.so`, para [traduzir uma queda](docs/atualizar-palworld.md#se-o-servidor-cair) |

A mesma fonte gera sempre o mesmo arquivo: o seu SHA-256 deve ser igual ao de [`SHA256SUMS`](SHA256SUMS).

## Endereços e layout

| Chave | Endereço (1.1.1) | O que é |
| --- | --- | --- |
| `GUObjectArray` | `0xc308238` | lista de todos os objetos |
| `GMalloc` | `0xc232c78` | alocador de memória |
| `GNatives` | `0xc306a60` | instruções do Blueprint |
| `FName::ToString` | `0x7b232f0` | nome para texto |
| `FName::FName` | `0x7b21e70` | texto para nome |
| `StaticConstructObject_Internal` | `0x7d663e0` | cria objetos |
| `UObject::ProcessEvent` | `0x7d2c050` | executa funções |
| `UObject::ProcessInternal` | `0x7d2b340` | executa Blueprint |
| `UObject::ProcessLocalScriptFunction` | `0x7d2b460` | executa Blueprint chamado por Blueprint |
| `UEngine::Tick` | `0xa573670` | roda a cada quadro |

- [docs/enderecos.md](docs/enderecos.md): para que serve cada um, os valores da 1.0.5 e da 1.1.0 e como achar de novo.
- [docs/layout-memoria.md](docs/layout-memoria.md): **387 campos de 35 classes**, com a posição de cada um.

## Ganchos

| Ligados | Desligados | Motivo |
| --- | --- | --- |
| `ProcessEvent`, `ProcessInternal`, `ProcessLocalScriptFunction` | `LoadMap` | endereço errado; derrubava o servidor |
| `EngineTick`, `BeginPlay`, `EndPlay` | `InitGameState` | só acontece antes de os mods carregarem |
| `ProcessConsoleExec`, `CallFunctionByNameWithArguments`, `LocalPlayerExec` | `AActorTick` | caro: roda a cada quadro, por ator |
| | `GameViewportClientTick`, `UStructLink` | sem uso num servidor |

Todas as opções em [docs/configuracao.md](docs/configuracao.md).

## Quando o Palworld atualizar

Todo update muda os endereços. **Desligue a atualização automática** e guarde uma cópia do executável atual: com ele, um
script acha os endereços novos em segundos.

```bash
scripts/comparar-enderecos.py palserver-antigo palserver-novo
```

Passo a passo em [docs/atualizar-palworld.md](docs/atualizar-palworld.md).

## Problemas comuns

| Sintoma | O que ver |
| --- | --- |
| O servidor cai no boot | rode `scripts/verificar.sh`; quase sempre é outra versão do Palworld |
| Nenhuma linha `[UE4SS]` no console | o `LD_PRELOAD` está sem o caminho completo, ou o painel da hospedagem o ignora |
| `version 'GLIBC_2.xx' not found` | você está com a lib de outro projeto; esta pede no máximo a 2.26 |
| Um mod não carrega | confira o `mods.txt` e se ele tem `Scripts/main.lua` ou `libs/main.so` |
| `[alado] sinal 11` | é uma queda, com a pilha logo abaixo; veja [como ler](docs/atualizar-palworld.md#se-o-servidor-cair) |

**Limites conhecidos:** só funciona no build indicado; não há interface gráfica; os ganchos da tabela acima ficam
desligados; e mods que leem posições próprias da memória precisam ser conferidos a cada versão do jogo.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| [`patches/`](patches) | as correções, uma por arquivo, com sintoma, causa e solução no começo |
| [`config/`](config) | os três `.ini` do servidor |
| [`scripts/`](scripts) | compilar, instalar, verificar e comparar versões |
| [`docker/`](docker) | a imagem do compilador |
| [`exemplos/`](exemplos) | mods prontos para copiar: dois em Lua e um completo só em C++ |
| [`docs/`](docs) | a documentação completa, com o [guia de mods](docs/guia-de-mods.md) |
| [`AGENTS.md`](AGENTS.md) | contexto para assistentes de código, em inglês; o `CLAUDE.md` só aponta para ele |

## Licença

[MIT](LICENSE), com os avisos de copyright das bases. Mantenha a atribuição à [UE4SS-RE](https://github.com/UE4SS-RE) e à
[rl-dev.de](https://rl-dev.de) em trabalhos derivados. A compilação baixa componentes com licenças próprias, incluindo
arquivos da Unreal Engine, da Epic Games: veja [CREDITOS.md](CREDITOS.md).

Projeto independente, sem relação com a Pocketpair ou a Epic Games.
