# Quando o Palworld atualizar

Toda atualização muda o executável, mesmo as pequenas. **Até refazer os endereços, o servidor cai com esta lib.**

## O que muda e o que não muda

| | Refazer? |
|---|---|
| `config/UE4SS_Addresses.ini` | **sempre** |
| `config/MemberVariableLayout.ini` | só se a versão da Unreal Engine mudar (o mesmo arquivo serviu da 1.0.5 à 1.1.1) |
| `libUE4SS.so` | não: a mesma lib serviu da 1.0.5 à 1.1.1 |
| Mods | confira os que usam endereços ou posições próprias |

## Antes de atualizar

1. Desligue a atualização automática do servidor. Se ele atualizar sozinho com a lib instalada, não sobe.
2. **Guarde uma cópia do executável atual**, `Pal/Binaries/Linux/PalServer-Linux-Shipping`. Ele é a referência para
   achar os endereços novos.

## Passo a passo

**1. Baixe a versão nova em outra pasta**, sem mexer no servidor:

```bash
steamcmd +force_install_dir /tmp/palworld-novo +login anonymous +app_update 2394010 validate +quit
```

**2. Compare os dois executáveis:**

```bash
scripts/comparar-enderecos.py palserver-antigo /tmp/palworld-novo/Pal/Binaries/Linux/PalServer-Linux-Shipping
```

Exemplo, da 1.1.0 para a 1.1.1:

```ini
[Addresses]
GUObjectArray = 0xc308238 ; 29 voto(s), igual
UObject::ProcessEvent = 0x7d2c050 ; 8 voto(s), igual
UEngine::Tick = 0xa573670 ; 2 voto(s), era 0xa573660
```

"Votos" são trechos da função que apontam para o mesmo resultado. Quanto mais, melhor. Poucos votos ou `NÃO ACHEI`
pedem conferência num desmontador ([como achar cada um](enderecos.md#como-achar-cada-um)). O script foi testado indo da
1.0.5 e da 1.1.0 para a 1.1.1 e acertou todos os endereços.

**3. Atualize os arquivos:** os endereços em `config/UE4SS_Addresses.ini`, e `BUILD_STEAM` e `SHA_JOGO` no começo de
`scripts/verificar.sh`.

**4. Teste fora da produção.** Suba um servidor à parte e confira:

| Conferir | Como |
|---|---|
| Endereços lidos | o console mostra `UE4SS_Addresses.ini: Nome = 0x...` para cada um |
| Gancho do quadro | `[alado] UEngine::Tick: vtable X -> UE4SS_Addresses.ini Y` |
| Sem quedas | nenhuma linha `[alado] sinal 11` |
| Lua no jogo | um mod com `ExecuteInGameThread` responde |
| Tempo | deixe rodando pelo menos meia hora, com os seus mods |

## Se o servidor cair

O console mostra onde (correção 9):

```
[UE4SS] [alado] sinal 11: RIP=0x... (/caminho/libUE4SS.so+0x944bb4) addr=0x0
[UE4SS] [alado]   #0 /caminho/libUE4SS.so+0x...
```

Se o endereço é do `PalServer-Linux-Shipping`, o suspeito é o `UE4SS_Addresses.ini`. Se é da `libUE4SS.so`, compile a
versão com símbolos, a partir da mesma fonte, e traduza:

```bash
SIMBOLOS=1 scripts/compilar.sh
addr2line -f -C -e saida/libUE4SS-simbolos.so 0x944bb4
```
