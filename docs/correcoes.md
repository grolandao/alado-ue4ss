# As 16 correções

O que o `alado-ue4ss` muda em relação ao [porte de base](https://github.com/XarminaEu/ue4ss-linux), com o problema que
levou a cada mudança. Quase todas saíram de quedas ou medições reais num servidor de Palworld com jogadores; a 16 apareceu no servidor de teste.

Treze são patches de código, em [`patches/`](../patches). Duas são opções de compilação (1 e 14), em
[`scripts/compilar.sh`](../scripts/compilar.sh). Uma é de configuração (8). O patch `00` não é uma correção: só faz a
compilação dar sempre o mesmo arquivo.

| Nº | Correção | Sem ela | Onde |
|---|---|---|---|
| [1](#1-exceções-c-no-runtime-errado) | Exceções C++ no runtime certo | o servidor aborta no boot | linker |
| [2](#2-endereços-lidos-de-um-arquivo) | Endereços lidos de um arquivo | cai ao iniciar os mods | patch 02 |
| [3](#3-posições-da-vtable-no-linux) | Posições da vtable no Linux | cai no alocador de memória | patch 03 |
| [4](#4-ponteiro-para-método) | Ponteiro para método de 16 bytes | `this` com lixo | patch 04 |
| [5](#5-construtor-de-fname) | Construtor de `FName` | cai ao criar um nome | patch 05 |
| [6](#6-acentos-nos-textos-do-lua) | Acentos nos textos do Lua | "ã" vira lixo | patch 06 |
| [7](#7-inicialização-completa) | Inicialização completa | `RegisterHook` não acha funções | patch 07 |
| [8](#8-layout-de-fproperty) | Layout de `FProperty` | arrays com lixo, divisão por zero | config |
| [9](#9-diagnóstico-de-quedas) | Diagnóstico de quedas | cai sem dizer onde | patch 09 |
| [10](#10-uma-trava-para-o-lua) | Uma trava para o Lua | quedas aleatórias | patch 10 |
| [11](#11-funções-virtuais-pelo-arquivo) | Funções virtuais pelo arquivo | `EngineTick` na função errada | patch 11 |
| [12](#12-tipos-de-propriedade-antes-dos-mods) | Tipos de propriedade antes dos mods | centenas de erros no boot | patch 12 |
| [13](#13-lua-parado-ao-desligar) | Lua parado ao desligar | cai no desligamento | patch 13 |
| [14](#14-api-do-unreal-para-mods-c) | API do Unreal para mods C++ | mods C++ não carregam | linker |
| [15](#15-menos-cpu) | Menos CPU | 4,7 a 13% da thread do jogo | patches 15a a 15d |
| [16](#16-gerador-de-sdk) | Gerador de SDK | `GenerateSDK()` derruba o servidor | patch 16 |

## 1. Exceções C++ no runtime errado

- **Sintoma:** SIGABRT no boot.
- **Causa:** o executável do Palworld exporta o próprio `__cxa_throw`, da libc++. A nossa lib, feita com a libstdc++,
  lançava exceções pela função dele e tentava capturar pela dela.
- **Solução:** ligar com `-Bsymbolic` e levar o runtime dentro da lib (`-static-libstdc++ -static-libgcc`).

## 2. Endereços lidos de um arquivo

- **Sintoma:** SIGSEGV ao iniciar os mods.
- **Causa:** sem símbolos no executável, o porte procurava `ProcessEvent`, `FName` e `GUObjectArray` por heurística e
  errava todos.
- **Solução:** `try_resolve` lê primeiro o `UE4SS_Addresses.ini`. Lista em [enderecos.md](enderecos.md).

## 3. Posições da vtable no Linux

- **Sintoma:** SIGSEGV no alocador de memória.
- **Causa:** as tabelas de funções virtuais do UE4SS são do Windows, em que o destrutor virtual ocupa uma entrada. No
  Linux ocupa duas, e tudo depois dele anda 8 bytes.
- **Solução:** `ue4ss_vtable_offset` soma 8 às posições depois do destrutor.

## 4. Ponteiro para método

- **Sintoma:** funções chamadas com o objeto errado.
- **Causa:** no Linux, um ponteiro para método tem 16 bytes: o endereço e um ajuste do `this`. O código preenchia só os
  8 primeiros, e o ajuste ficava com lixo.
- **Solução:** `bit_cast_mfp` preenche os dois, com ajuste zero.

## 5. Construtor de `FName`

- **Sintoma:** SIGSEGV em `FName::FName`.
- **Causa:** o construtor era chamado como função livre. Na convenção do Linux isso desloca os argumentos: o texto ia no
  lugar do `this`.
- **Solução:** chamar passando o `this`.

## 6. Acentos nos textos do Lua

- **Sintoma:** "ã" chegava ao jogo como dois caracteres sem sentido.
- **Causa:** o texto do Lua, em UTF-8, era copiado byte a byte.
- **Solução:** `to_u16string` decodifica UTF-8. Texto inválido é lido como Latin-1.

## 7. Inicialização completa

- **Sintoma:** `RegisterHook("/Script/Pal.Classe:Função")` não achava a função.
- **Causa:** o porte pulava parte da inicialização no Linux, porque ela caía.
- **Solução:** com as correções 2 a 5 ela funciona, e volta a rodar. `UE4SS_LIMITED_INIT=1` traz o modo antigo.

## 8. Layout de `FProperty`

- **Sintoma:** SIGFPE ao aumentar um `TArray` pelo Lua; arrays de struct com lixo.
- **Causa:** no Linux, `FProperty` começa 4 bytes antes do que no Windows.
- **Solução:** `ArrayDim = 0x34` e `ElementSize = 0x38` no `MemberVariableLayout.ini`. Explicação em
  [layout-memoria.md](layout-memoria.md#a-diferença-do-linux-fproperty).

## 9. Diagnóstico de quedas

- **Sintoma:** o servidor caía sem dizer onde.
- **Solução:** o console recebe a instrução, o endereço inválido e a pilha, como `módulo+deslocamento`. Como traduzir:
  [atualizar-palworld.md](atualizar-palworld.md#se-o-servidor-cair).

## 10. Uma trava para o Lua

- **Sintoma:** SIGSEGV em pontos aleatórios do interpretador Lua. Cinco numa noite.
- **Causa:** os estados Lua de um mod (principal, `LoopAsync` e ganchos) dividem a memória e o coletor de lixo, mas
  rodavam em duas threads ao mesmo tempo.
- **Solução:** toda chamada ao Lua segura a mesma trava.
- **Teste:** um mod que cria lixo no `LoopAsync` a cada 1 ms derrubava a versão anterior em 35 segundos, duas vezes
  seguidas. A corrigida rodou 10 minutos, 34 mil ciclos, sem cair.
- **Consequência para quem escreve mods:** `LoopAsync` agora segura a thread do jogo enquanto roda. Use-o só para
  agendar; o trabalho vai no `ExecuteInGameThread`.

## 11. Funções virtuais pelo arquivo

- **Sintoma:** o gancho `EngineTick` caía na função errada.
- **Causa:** o `UEngine` tem uma vtable própria no Linux, e a correção 3 não basta para ele.
- **Solução:** chaves `Classe::Função` no `UE4SS_Addresses.ini` substituem o endereço calculado. O log mostra os dois.

## 12. Tipos de propriedade antes dos mods

- **Sintoma:** `Property type 'ObjectProperty' not supported`, 369 vezes no primeiro segundo.
- **Causa:** os leitores de propriedades só eram registrados depois de os mods Lua já estarem rodando.
- **Solução:** registrar antes.

## 13. Lua parado ao desligar

- **Sintoma:** SIGSEGV no desligamento.
- **Causa:** o jogo sai com `exit()`, que destrói o log e o Lua enquanto o `LoopAsync` ainda roda.
- **Solução:** na saída, a trava da correção 10 é pega e não é mais solta: nenhum Lua volta a rodar.

## 14. API do Unreal para mods C++

- **Sintoma:** um mod C++ (`Mods/<nome>/libs/main.so`) não carregava, por falta de `StaticFindObject`, `UFunction`,
  `FProperty` e outros.
- **Causa:** a opção usada na correção 1 escondia todos os símbolos.
- **Solução:** esconder só os do runtime de C++.

## 15. Menos CPU

O UE4SS gastava de 4,7 a 13% da thread do jogo em produção. Quatro mudanças, sem alterar o que os mods veem:

| Patch | Antes | Depois |
|---|---|---|
| 15a | a cada objeto destruído, três listas enormes percorridas inteiras | remoção direta, por um mapa de posições |
| 15b | trava e contadores atômicos em cada gancho, mesmo sem callback | leitura de um ponteiro; sem callback, vai direto à função original |
| 15c | nome completo da função montado a cada Blueprint executado | comparação sem alocar memória |
| 15d | hierarquia de classes percorrida a cada objeto criado | sai na hora se não há `NotifyOnNewObject` |

Parte da thread do jogo gasta pelo UE4SS, medida com `perf` (999 Hz) no mesmo mundo e com os mesmos mods, no Palworld
1.0.5:

| Situação | Antes | Depois |
|---|---|---|
| Servidor ocioso, 30 s | 17,3% | **7,9%** |
| Criar 50 mil objetos e limpar, 20 s | 43,9% | **9,8%** |
| 120 Pals criados, 20 s | 6,0% | 5,4% |
| 400 mil chamadas do Lua ao jogo | 36,5% | 37,2% (é o próprio Lua) |

Em produção, com 8 jogadores, a lib ficou em 0,67% do processo inteiro.

## 16. Gerador de SDK

- **Sintoma:** SIGSEGV ao chamar `GenerateSDK()` ou `GenerateLuaTypes()`.
- **Causa:** dois arquivos da base definem, no mesmo namespace, tipos diferentes com o nome `GeneratedFile`. O ligador
  ficava com o construtor de um só, e o gerador usava memória com o formato do outro.
- **Solução:** um dos tipos passa a se chamar `SdkGeneratedFile`.
- **Teste:** no Palworld 1.1.1, sem jogadores, gerou 2.289 arquivos `.hpp` em meio segundo.
