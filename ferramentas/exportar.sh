#!/bin/sh
# Exporta o jogo para Windows com os créditos e as licenças ao lado. Uso: ferramentas/exportar.sh [pasta]
# Precisa dos modelos de exportação da Godot 4.8 instalados.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-D:/dev/rpg-fronteira/.ferramentas/godot/Godot_v4.8-stable_win64_console.exe}"
PASTA="${1:-build}"
mkdir -p "$PASTA/licencas"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Windows Desktop" "$(cd "$PASTA" && pwd -W)/Fronteira.exe"
"$GODOT" --headless --path . -s ferramentas/licenca_godot.gd -- "$(cd "$PASTA" && pwd -W)/licencas/Godot.txt"
cp interface/fontes/OFL-*.txt "$PASTA/licencas/"
cp CREDITOS.md "$PASTA/CREDITOS.txt"
test -s "$PASTA/Fronteira.exe" && test -s "$PASTA/Fronteira.pck" && test -s "$PASTA/licencas/Godot.txt"
ls -l "$PASTA"
