#!/usr/bin/env bash
# =====================================================================================================
# compilar.sh: baixa a base, aplica as correções de patches/ e gera saida/libUE4SS.so
#
# Uso:
#   scripts/compilar.sh                 compila a versão normal
#   SIMBOLOS=1 scripts/compilar.sh      compila com símbolos (-g), para traduzir a pilha de um crash
#   JOBS=4 scripts/compilar.sh          limita quantos arquivos compila ao mesmo tempo
#   MOD=exemplos/OlaNativo scripts/compilar.sh
#                                       compila um mod C++; sai em saida/Mods/<nome>/libs/main.so
#                                       (o config.ini do mod, se houver, vai junto)
#
# Precisa só de git e Docker. Nada é instalado na sua máquina: o compilador fica na imagem.
# =====================================================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
JOBS="${JOBS:-$(nproc)}"
SIMBOLOS="${SIMBOLOS:-0}"
MOD="${MOD:-}"
if [[ -n "$MOD" ]]; then
  [[ -f "$MOD/CMakeLists.txt" ]] || { echo "ERRO: não achei $MOD/CMakeLists.txt"; exit 1; }
  MOD="$(cd "$MOD" && pwd)"
fi

# A base fica presa num commit: a mesma fonte hoje e daqui a um ano.
BASE_REPO=https://github.com/XarminaEu/ue4ss-linux.git
BASE_COMMIT=e87756a8dcbd189b7728f6f0ebcb380915b5d4a1

# "Shipping" = sem as verificações de desenvolvimento, igual ao executável do jogo.
CONFIG=Game__Shipping__Linux64
IMAGEM=alado-ue4ss-build
FONTE="$RAIZ/.trabalho/fonte"
CACHE="$RAIZ/.trabalho/cache"
SAIDA="$RAIZ/saida"

# --- 1. Fonte: commit fixo + patches. Só refaz quando os patches mudam, para não recompilar tudo ------
if [[ ! -d "$FONTE/.git" ]]; then
  echo "== baixando a base ($BASE_COMMIT)"
  git clone --quiet "$BASE_REPO" "$FONTE"
fi
marca="$BASE_COMMIT $(cat "$RAIZ"/patches/*.patch | sha256sum | cut -d' ' -f1)"
if [[ "$(cat "$RAIZ/.trabalho/marca" 2>/dev/null || true)" != "$marca" ]]; then
  git -C "$FONTE" checkout --quiet --force "$BASE_COMMIT"
  for patch in "$RAIZ"/patches/*.patch; do
    echo "== aplicando $(basename "$patch")"
    git -C "$FONTE" apply "$patch"
  done
  echo "$marca" > "$RAIZ/.trabalho/marca"
fi

# Mod C++: entra como mais uma pasta de cppmods/, montada só para leitura
ALVO=UE4SS; MONTAR=()
git -C "$FONTE" checkout --quiet -- cppmods/CMakeLists.txt
if [[ -n "$MOD" ]]; then
  ALVO="$(basename "$MOD")"
  mkdir -p "$FONTE/cppmods/$ALVO"
  echo "add_subdirectory(\"$ALVO\")" >> "$FONTE/cppmods/CMakeLists.txt"
  MONTAR=(--volume "$MOD:/src/cppmods/$ALVO:ro")
fi

# --- 2. Imagem do compilador --------------------------------------------------------------------------
docker build --tag "$IMAGEM" "$RAIZ/docker"

# --- 3. Compilação ------------------------------------------------------------------------------------
# Opções do linker (correções 1 e 14, ver docs/correcoes.md):
#   -static-libstdc++ -static-libgcc   leva o runtime de C++ dentro do .so (o servidor não precisa ter)
#   -Bsymbolic                         a lib usa os PRÓPRIOS símbolos; sem isso, as exceções C++ caem no
#                                      runtime do Palworld e o servidor aborta no boot
#   --exclude-libs <runtime>           esconde só o runtime; a API do Unreal continua visível para mods C++
LINKER='-static-libstdc++ -static-libgcc -Wl,-Bsymbolic'
LINKER+=' -Wl,--exclude-libs,libstdc++.a:libsupc++.a:libgcc.a:libgcc_eh.a'

PASTA_BUILD="build_$CONFIG"; EXTRA=""; NOME=libUE4SS.so
if [[ "$SIMBOLOS" == 1 ]]; then PASTA_BUILD+="_g"; EXTRA="-g"; NOME=libUE4SS-simbolos.so; fi
if [[ -n "$MOD" ]]; then NOME="Mods/$ALVO/libs/main.so"; mkdir -p "$SAIDA/Mods/$ALVO/libs"; fi

mkdir -p "$CACHE/cargo" "$SAIDA"
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp --env CARGO_HOME=/cache/cargo --env RUSTUP_HOME=/opt/rust \
  --env CONFIG="$CONFIG" --env PASTA_BUILD="$PASTA_BUILD" --env EXTRA="$EXTRA" \
  --env LINKER="$LINKER" --env JOBS="$JOBS" --env NOME="$NOME" --env ALVO="$ALVO" \
  --volume "$FONTE:/src" --volume "$CACHE:/cache" --volume "$SAIDA:/saida" "${MONTAR[@]}" \
  "$IMAGEM" bash -euc '
    export PATH=/opt/cargo/bin:$PATH
    # Servidor dedicado não tem tela nem teclado: GUI e input ficam fora (e com eles a libX11).
    cmake -B "$PASTA_BUILD" -G Ninja -Wno-dev \
      -DCMAKE_BUILD_TYPE="$CONFIG" \
      -DCMAKE_C_FLAGS="$EXTRA" -DCMAKE_CXX_FLAGS="$EXTRA" \
      -DUE4SS_GUI_ENABLED=OFF -DUE4SS_INPUT_ENABLED=OFF -DUE4SS_PROFILERS=OFF \
      -DCMAKE_SHARED_LINKER_FLAGS="$LINKER"
    cmake --build "$PASTA_BUILD" --target "$ALVO" -j"$JOBS"
    cp "$(find "$PASTA_BUILD" -name "lib$ALVO.so" | head -1)" "/saida/$NOME"
    echo "== bibliotecas de que o resultado depende"
    objdump -p "/saida/$NOME" | grep NEEDED
    echo "== maior glibc exigida"
    objdump -T "/saida/$NOME" | grep -o "GLIBC_[0-9.]*" | sort -Vu | tail -1
  '

# --- 4. Resultado -------------------------------------------------------------------------------------
cd "$SAIDA"
if [[ -z "$MOD" ]]; then sha256sum "$NOME" | tee "$NOME.sha256"
elif [[ -f "$MOD/config.ini" ]]; then cp "$MOD/config.ini" "Mods/$ALVO/"; fi
echo "== pronto: $SAIDA/$NOME"
