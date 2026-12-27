#!/usr/bin/env python3
"""Baixa do repositório do PCjs o que a página offline precisa e monta a pasta assets/ ao lado dela.

uso: python3 monta.py

As ROMs (BIOS do AT e da placa EGA) têm copyright da IBM; por isso não estão neste repositório. O
commit é o mesmo da versão online: ao trocar um, troque o outro (BASE em ../index.html)."""
import json
import pathlib
import urllib.request

BASE = "https://raw.githubusercontent.com/jeffpar/pcjs/fa3f87b24b89d2ca6f605c120d7e4c387c01b588"
EMULADOR = "/machines/pcx86/releases/2.32/pcx86-uncompiled.js"
CSS = "/machines/pcx86/xsl/components.css"
ROMS = ["/machines/pcx86/ibm/5170/rom/bios/1985-11-15/ATBIOS-REV3.json5",
        "/machines/pcx86/ibm/video/ega/1984-09-13/IBM-EGA.json5"]
LICENCA = "/LICENSE.txt"


def baixa(caminho):
    print("baixando", caminho.rsplit("/", 1)[1])
    with urllib.request.urlopen(BASE + caminho) as r:
        return r.read().decode("utf-8")


def troca(texto, de, para):
    if texto.count(de) != 1:
        raise SystemExit(f"o emulador mudou: não achei {de!r}")
    return texto.replace(de, para)


# As verificações de depuração deixam a máquina mais lenta.
emulador = baixa(EMULADOR)
emulador = troca(emulador, "const DEBUG = true;", "const DEBUG = false;")
emulador = troca(emulador, "var DEBUGGER = true;", "var DEBUGGER = false;")
recursos = {"parms": "{}", **{rom: baixa(rom) for rom in ROMS}}

arquivos = {
    "pcx86.js": emulador,
    "pcjs.css": baixa(CSS),
    "PCJS-LICENSE.txt": baixa(LICENCA),
    # O PCjs consulta window.resources antes de ir à rede.
    "roms.js": "/* ROMs do BIOS do AT (15/11/1985) e da placa EGA (13/09/1984), copiadas do PCjs. */\n"
               "window.resources = " + json.dumps(recursos, ensure_ascii=False) + ";\n",
}
pasta = pathlib.Path(__file__).resolve().parent / "assets"
pasta.mkdir(exist_ok=True)
for nome, texto in arquivos.items():
    (pasta / nome).write_bytes(texto.encode("utf-8"))
print("pronto: abra", pasta.parent / "index.html")
