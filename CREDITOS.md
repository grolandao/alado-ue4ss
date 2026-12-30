# Créditos

O `alado-ue4ss` existe porque outras pessoas fizeram a parte difícil antes. A cadeia, do começo ao fim:

| Projeto | Autores | O que é | Licença |
|---|---|---|---|
| [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) | UE4SS-RE, Narknon e colaboradores | o UE4SS original, para Windows: Lua, mods C++, ganchos e a API do Unreal | MIT |
| [RE-UE4SS-Linux](https://github.com/calebm02/RE-UE4SS-Linux) | calebm02 | o primeiro porte para Linux | MIT |
| [ue4ss-linux](https://github.com/XarminaEu/ue4ss-linux) | Robin Oliver Lucas ([rl-dev.de](https://rl-dev.de)) | o porte nativo para Linux, **a base direta deste repositório** (commit `e87756a`) | MIT |
| **alado-ue4ss** | Leonardo Soares, Domínio Alado | as 16 correções, os endereços e o layout do Palworld 1.1.1 e a compilação para glibc 2.28 | MIT |

## O que é nosso

- os patches em [`patches/`](patches);
- os endereços de [`config/UE4SS_Addresses.ini`](config/UE4SS_Addresses.ini) e o ajuste de `FProperty` no
  `MemberVariableLayout.ini`;
- os scripts, a imagem de compilação e a documentação.

Todo o resto do código é das bases. Ele **não está copiado aqui**: `scripts/compilar.sh` baixa do repositório original.

## Componentes que vão dentro da lib compilada

Lua, PolyHook 2, Zydis, fmt, glaze, patternsleuth e outros, cada um com a sua licença, listados no
repositório de base. O código de base também traz arquivos da Unreal Engine, da **Epic Games**, sob a licença dela.

## Marcas

Projeto independente, sem relação com a Pocketpair, a Epic Games ou a Valve. Palworld é marca da Pocketpair, Inc.
