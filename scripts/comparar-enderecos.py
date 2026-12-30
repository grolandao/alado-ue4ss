#!/usr/bin/env python3
"""Acha os endereços do UE4SS_Addresses.ini numa versão nova do Palworld.

Uso:
    scripts/comparar-enderecos.py EXECUTAVEL_ANTIGO EXECUTAVEL_NOVO [UE4SS_Addresses.ini]

EXECUTAVEL_ANTIGO é o PalServer-Linux-Shipping para o qual o .ini vale; EXECUTAVEL_NOVO, o da versão nova.
O resultado sai na tela no formato do .ini. Nenhum arquivo é alterado.

Como funciona:
  * Funções: o código da maioria não muda entre versões próximas, só muda de lugar. O script pega trechos
    de 16 bytes da função antiga que existam UMA única vez no executável novo e calcula onde ela começa.
  * Dados globais (GUObjectArray, GMalloc, GNatives): não têm código para comparar. O script acha as
    instruções que leem o global no executável antigo, procura as mesmas instruções no novo e lê delas o
    endereço novo.

O número de votos diz quantos trechos concordam. Resultado com poucos votos, ou "NÃO ACHEI", precisa ser
conferido num desmontador. Endereço errado derruba o servidor: teste sempre fora da produção.
"""
import collections
import mmap
import re
import struct
import sys
from pathlib import Path

DADOS = {"GUObjectArray", "GMalloc", "GNatives"}
TRECHO = 16


class Executavel:
    """ELF de 64 bits: converte entre endereço na memória e posição no arquivo."""

    def __init__(self, caminho):
        with open(caminho, "rb") as arquivo:
            self.bytes = mmap.mmap(arquivo.fileno(), 0, access=mmap.ACCESS_READ)
        if self.bytes[:4] != b"\x7fELF":
            sys.exit(f"{caminho} não é um executável Linux (ELF)")
        inicio = struct.unpack_from("<Q", self.bytes, 32)[0]
        tamanho, quantos = struct.unpack_from("<HH", self.bytes, 54)
        self.segmentos = []
        for i in range(quantos):
            tipo, flags, pos, end, _, no_arquivo, _, _ = struct.unpack_from("<IIQQQQQQ", self.bytes, inicio + i * tamanho)
            if tipo == 1:  # PT_LOAD
                self.segmentos.append((end, pos, no_arquivo, bool(flags & 1)))

    def posicao(self, endereco):
        for end, pos, tam, _ in self.segmentos:
            if end <= endereco < end + tam:
                return pos + endereco - end
        return None

    def endereco(self, posicao):
        for end, pos, tam, _ in self.segmentos:
            if pos <= posicao < pos + tam:
                return end + posicao - pos
        return None

    def codigo(self):
        return [(pos, pos + tam) for _, pos, tam, executavel in self.segmentos if executavel]

    def unico(self, trecho):
        """Posição do trecho, se ele existir exatamente uma vez."""
        achou = self.bytes.find(trecho)
        if achou < 0 or self.bytes.find(trecho, achou + 1) >= 0:
            return None
        return achou


def achar_funcao(antigo, novo, endereco):
    base = antigo.posicao(endereco)
    if base is None:
        return []
    votos = collections.Counter()
    for desvio in range(0, 0x90, 0x10):
        achou = novo.unico(antigo.bytes[base + desvio : base + desvio + TRECHO])
        if achou is not None:
            votos[novo.endereco(achou) - desvio] += 1
    return votos.most_common(2)


def referencias(exe, alvos):
    """Instruções que citam cada global: por deslocamento relativo (RIP) ou por endereço absoluto de 32 bits."""
    achados = collections.defaultdict(list)
    relativo = re.compile(rb"[\x48\x4c][\x8b\x8d\x89\x3b\x03][\x05\x0d\x15\x1d\x25\x2d\x35\x3d]")
    absolutos = {struct.pack("<I", alvo): alvo for alvo in alvos}
    absoluto = re.compile(b"|".join(re.escape(b) for b in absolutos))
    for inicio, fim in exe.codigo():
        for m in relativo.finditer(exe.bytes, inicio, fim - 8):
            alvo = exe.endereco(m.end()) + 4 + struct.unpack_from("<i", exe.bytes, m.end())[0]
            if alvo in alvos:
                achados[alvo].append((m.end(), True))
        for m in absoluto.finditer(exe.bytes, inicio, fim - 8):
            achados[absolutos[m.group()]].append((m.start(), False))
    return achados


def achar_dado(antigo, novo, usos, limite=40):
    votos = collections.Counter()
    passo = max(1, len(usos) // limite)
    for pos, relativo in usos[::passo][:limite]:
        depois = antigo.bytes[pos + 4 : pos + 4 + TRECHO]
        achou = novo.unico(depois)
        if achou is None or novo.bytes[achou - 7 : achou - 4] != antigo.bytes[pos - 3 : pos]:
            continue
        if relativo:
            votos[novo.endereco(achou) + struct.unpack_from("<i", novo.bytes, achou - 4)[0]] += 1
        else:
            votos[struct.unpack_from("<I", novo.bytes, achou - 4)[0]] += 1
    return votos.most_common(2)


def ler_ini(caminho):
    enderecos = {}
    for linha in Path(caminho).read_text(encoding="utf-8").splitlines():
        nome, igual, valor = linha.split(";")[0].partition("=")
        if igual:
            enderecos[nome.strip()] = int(valor.strip(), 16)
    return enderecos


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    antigo, novo = Executavel(sys.argv[1]), Executavel(sys.argv[2])
    padrao = Path(__file__).resolve().parent.parent / "config" / "UE4SS_Addresses.ini"
    enderecos = ler_ini(sys.argv[3] if len(sys.argv) == 4 else padrao)

    usos = referencias(antigo, {v for k, v in enderecos.items() if k in DADOS})
    faltou = 0
    print("[Addresses]")
    for nome, valor in enderecos.items():
        achados = achar_dado(antigo, novo, usos[valor]) if nome in DADOS else achar_funcao(antigo, novo, valor)
        if not achados or (len(achados) > 1 and achados[0][1] == achados[1][1]):
            faltou += 1
            print(f"; {nome}: NÃO ACHEI (era {valor:#x}, candidatos: {[hex(a) for a, _ in achados]})")
            continue
        endereco, votos = achados[0]
        estado = "igual" if endereco == valor else f"era {valor:#x}"
        print(f"{nome} = {endereco:#x} ; {votos} voto(s), {estado}")
    return 1 if faltou else 0


if __name__ == "__main__":
    sys.exit(main())
