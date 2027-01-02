# Changelog

Formato do [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/); versões no estilo
[SemVer](https://semver.org/lang/pt-BR/).

## [Não lançado]

- Guia: `FUObjectArray::AllocateSerialNumber` derruba o servidor, e o que usar no lugar. O binário não muda.
- Guia: quais campos do golpe mudam o dano, e por que mudar só um.
- Guia: tabelas do jogo também se mudam na memória, com um mod em C++; saiu o exemplo dos níveis de base, que não funcionou.

## [1.0.0] - 2026-12-29

Primeira versão pública. É a versão final usada na produção do Domínio Alado, para o **Palworld 1.1.1** (servidor
dedicado Linux, build Steam 27406539).

- As [16 correções](docs/correcoes.md) sobre o `ue4ss-linux`, commit `e87756a`.
- Endereços, layout de memória e configuração da produção.
- Compilação para glibc 2.28, com o mesmo SHA-256 para a mesma fonte.
- Scripts para compilar, instalar, verificar e achar os endereços numa versão nova do jogo.
- [Guia de mods](docs/guia-de-mods.md) e três exemplos: `OlaPalworld`, `ListarClasses` (Lua) e `OlaNativo` (completo só em C++).
- [`AGENTS.md`](AGENTS.md): contexto para assistentes de código.

Diferenças para o binário que rodou na produção:

- a marca no log, agora `[alado]`;
- o pacote de arquivos padrão embutido na lib, que não leva mais a hora da compilação;
- a correção 16, feita depois: só mexe no gerador de SDK, que um servidor em uso não chama.
