#!/usr/bin/env bash
# Gera um disquete de 720K. uso: disquete.sh saida.img arquivo...
# Fontes e .BAT vao com CRLF, tenham ou nao no repositorio.
set -euo pipefail
img="$1"; shift
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
for f in "$@"; do
  d="$tmp/$(basename "$f" | tr a-z A-Z)"
  case "$d" in *.PAS|*.BAT) sed 's/\r$//; s/$/\r/' "$f" > "$d";; *) cp "$f" "$d";; esac
done
rm -f "$img"; mformat -C -f 720 -i "$img" ::; mcopy -i "$img" "$tmp"/* ::
