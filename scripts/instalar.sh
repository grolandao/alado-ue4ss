#!/usr/bin/env bash
# =====================================================================================================
# instalar.sh: copia o libUE4SS.so e os 3 .ini para o servidor de Palworld
#
# Uso:  scripts/instalar.sh /caminho/do/PalServer [libUE4SS.so]
#
#   /caminho/do/PalServer   pasta que tem o PalServer.sh
#   libUE4SS.so             opcional; o padrão é saida/libUE4SS.so (o que compilar.sh gera)
#
# Rode com o servidor PARADO. O que já existir é guardado em ue4ss/anterior-<data>/ antes de ser trocado.
# A pasta Mods/ nunca é apagada.
# FORCAR=1 instala mesmo se a versão do Palworld não for a suportada (o servidor provavelmente vai cair).
# =====================================================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SERVIDOR="${1:?Uso: scripts/instalar.sh /caminho/do/PalServer [libUE4SS.so]}"
LIB="${2:-$RAIZ/saida/libUE4SS.so}"
SERVIDOR="$(cd "$SERVIDOR" && pwd)"
JOGO="$SERVIDOR/Pal/Binaries/Linux/PalServer-Linux-Shipping"
DESTINO="$SERVIDOR/Pal/Binaries/Linux/ue4ss"

[[ -f "$JOGO" ]] || { echo "ERRO: não achei $JOGO"; exit 1; }
[[ -f "$LIB" ]]  || { echo "ERRO: não achei $LIB (compile antes ou baixe da página de Releases)"; exit 1; }

# 1. A versão do jogo tem de ser a mesma dos endereços
if ! "$RAIZ/scripts/verificar.sh" --so-o-jogo "$SERVIDOR"; then
  [[ "${FORCAR:-0}" == 1 ]] || { echo "Nada foi instalado. Veja docs/atualizar-palworld.md"; exit 1; }
  echo "AVISO: instalando mesmo assim (FORCAR=1)"
fi

# 2. Trocar a lib com o servidor no ar derruba o processo
for exe in /proc/[0-9]*/exe; do
  if [[ "$(readlink "$exe" 2>/dev/null || true)" == "$JOGO" ]]; then
    echo "ERRO: o servidor está rodando (processo $(basename "$(dirname "$exe")")). Pare antes de instalar."; exit 1
  fi
done

# 3. Guarda o que existe e copia
mkdir -p "$DESTINO/Mods"
ANTERIOR="$DESTINO/anterior-$(date +%Y%m%d-%H%M%S)"
for arq in libUE4SS.so UE4SS_Addresses.ini MemberVariableLayout.ini UE4SS-settings.ini; do
  if [[ -f "$DESTINO/$arq" ]]; then mkdir -p "$ANTERIOR"; cp -p "$DESTINO/$arq" "$ANTERIOR/"; fi
done
[[ -d "$ANTERIOR" ]] && echo "versão anterior guardada em $ANTERIOR"
install -m 755 "$LIB" "$DESTINO/libUE4SS.so"
install -m 644 "$RAIZ"/config/*.ini "$DESTINO/"
[[ -f "$DESTINO/Mods/mods.txt" ]] || echo "; NomeDoMod : 1 liga, NomeDoMod : 0 desliga" > "$DESTINO/Mods/mods.txt"

echo
echo "Instalado em $DESTINO"
echo "Agora inicie o servidor com a lib pré-carregada:"
echo
echo "  LD_PRELOAD=\"$DESTINO/libUE4SS.so\" \"$JOGO\" Pal -useperfthreads -NoAsyncLoadingThread -UseMultithreadForDS"
