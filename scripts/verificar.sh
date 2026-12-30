#!/usr/bin/env bash
# =====================================================================================================
# verificar.sh: confere se o servidor é a versão certa do Palworld e se a instalação está inteira
#
# Uso:  scripts/verificar.sh /caminho/do/PalServer
#       scripts/verificar.sh --so-o-jogo /caminho/do/PalServer     confere só a versão do Palworld
#
# Só lê, não altera nada. Sai com 0 se está tudo certo e 1 se algo não confere.
# =====================================================================================================
set -euo pipefail

# Palworld 1.1.1, servidor dedicado Linux (app 2394010 da Steam)
BUILD_STEAM=27406539
SHA_JOGO=0ff59e0565e230a499a08d362c54473b1395013898ddb7e18263d193dfc8bdc5

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
SO_O_JOGO=0
if [[ "${1:-}" == --so-o-jogo ]]; then SO_O_JOGO=1; shift; fi
SERVIDOR="${1:?Uso: scripts/verificar.sh [--so-o-jogo] /caminho/do/PalServer}"
JOGO="$SERVIDOR/Pal/Binaries/Linux/PalServer-Linux-Shipping"
UE="$SERVIDOR/Pal/Binaries/Linux/ue4ss"

falhas=0
certo()  { echo "  OK     $*"; }
errado() { echo "  FALHA  $*"; falhas=$((falhas + 1)); }
aviso()  { echo "  AVISO  $*"; }
sha()    { sha256sum "$1" | cut -d' ' -f1; }

echo "Palworld"
[[ -f "$JOGO" ]] || { errado "não achei $JOGO"; exit 1; }
if [[ "$(sha "$JOGO")" == "$SHA_JOGO" ]]; then
  certo "executável do Palworld 1.1.1 (build Steam $BUILD_STEAM)"
else
  build="$(sed -n 's/.*"buildid"[^0-9]*\([0-9]*\).*/\1/p' "$SERVIDOR/steamapps/appmanifest_2394010.acf" 2>/dev/null || true)"
  errado "o executável não é o do build $BUILD_STEAM (o seu: ${build:-desconhecido}); os endereços não servem"
fi

if [[ "$SO_O_JOGO" == 0 ]]; then
  echo "UE4SS"
  if [[ -f "$UE/libUE4SS.so" ]]; then
    soma="$(sha "$UE/libUE4SS.so")"
    if grep -q "^$soma " "$RAIZ/SHA256SUMS" 2>/dev/null; then certo "libUE4SS.so é o binário publicado"
    else aviso "libUE4SS.so não é o binário publicado (normal se você mudou o código): $soma"; fi
  else errado "falta $UE/libUE4SS.so"; fi

  for arq in UE4SS_Addresses.ini MemberVariableLayout.ini UE4SS-settings.ini; do
    if   [[ ! -f "$UE/$arq" ]];                 then errado "falta $arq"
    elif cmp -s "$UE/$arq" "$RAIZ/config/$arq"; then certo "$arq"
    elif [[ "$arq" == UE4SS-settings.ini ]];    then aviso "$arq foi alterado"
    else errado "$arq é diferente do deste repositório"; fi
  done
  [[ -f "$UE/Mods/mods.txt" ]] && certo "Mods/mods.txt" || aviso "sem Mods/mods.txt: nenhum mod será carregado"
fi

if (( falhas )); then echo "Resultado: $falhas problema(s)"; exit 1; fi
echo "Resultado: tudo certo"
