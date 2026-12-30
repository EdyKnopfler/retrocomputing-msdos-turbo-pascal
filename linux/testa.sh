#!/usr/bin/env bash
# Compila e roda os testes no Linux. uso: testa.sh [t_xxx [caso]]; sem nada, todos
set -uo pipefail
cd "$(dirname "$0")/.."
raiz="$PWD"; sai="$raiz/linux/testes"; ruim=0
mkdir -p "$sai/units"
lista="${1:-$(cd testes; ls T_*.PAS)}"
for t in $lista; do
  t="$(basename "${t^^}" .PAS)"
  fpc -v0 -l- -Cr- -Fulinux -Fufontes -Futestes -FU"$sai/units" -o"$sai/${t,,}" "testes/$t.PAS" || { ruim=1; continue; }
  (cd "$sai" && "./${t,,}" ${2:-} > /dev/null 2>&1 < /dev/null) || ruim=1
  cat "$sai/$t.LOG"
done
exit $ruim
