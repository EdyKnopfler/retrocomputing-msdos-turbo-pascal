#!/usr/bin/env bash
# Compila a lojinha e o SEMEIA com o Free Pascal, na pasta linux/lojinha
set -euo pipefail
cd "$(dirname "$0")/.."
sai=linux/lojinha
mkdir -p "$sai/units"
for p in LOJINHA SEMEIA; do
  fpc -v0 -l- -O2 -Fulinux -Fufontes -FU"$sai/units" -o"$sai/${p,,}" "fontes/$p.PAS"
done
[ -e "$sai/LOJINHA.CFG" ] || cp linux/LOJINHA.CFG "$sai/"
echo "Pronto. Para usar:  $sai/lojinha"
