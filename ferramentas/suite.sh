#!/bin/sh
# Suíte em paralelo, um processo por arquivo. Uso: ferramentas/suite.sh [test_a.gd test_b.gd ...]
# GODOT aponta para o executável; APPDATA vai para pasta temporária, para nunca tocar em save real.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-D:/dev/rpg-fronteira/.ferramentas/godot/Godot_v4.8-stable_win64_console.exe}"
T="$(mktemp -d)"; export GODOT T; APPDATA="$(cygpath -w "$T")"; export APPDATA
timeout 280 "$GODOT" --headless --path . --import > "$T/import.txt" 2>&1
[ $# -gt 0 ] || set -- $(cd testes && ls test_*.gd)
printf '%s\n' "$@" | xargs -P "${PARALELO:-3}" -I{} sh -c 'timeout 280 "$GODOT" --headless --path . -s ferramentas/rodar_parte.gd -- {} > "$T/{}.log" 2>&1 || echo "PROBLEMA {}"'
grep -hE "FALHOU|SCRIPT ERROR|Parse Error" "$T"/*.log | sort | uniq -c
grep -hE "[0-9]+ testes," "$T"/*.log | awk '{t+=$1; f+=$3} END {printf "%d testes, %d falhas, %d arquivos terminaram\n", t, f, NR}'
echo "arquivos pedidos: $#; logs em $T"
