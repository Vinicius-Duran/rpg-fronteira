#!/bin/sh
# Refaz modelos/criaturas/*.glb. Uso: ferramentas/criaturas/gerar.sh [nome ...]; sem nome, todos.
# Os .blend baixados não são de confiança: sempre sem scripts deles, e nada nosso mora na pasta deles.
cd "$(dirname "$0")/../.." || exit 1
BLENDER="${BLENDER:-D:/dev/rpg-fronteira/.ferramentas/blender/blender-4.5.18-windows-x64/blender.exe}"
ORIGEM="${ORIGEM:-D:/dev/rpg-fronteira/.ferramentas/modelos-baixados/parte-3}"
mkdir -p modelos/criaturas
AQUI="$(cygpath -m "$PWD" 2>/dev/null || pwd)"
[ $# -gt 0 ] || set -- redcap lobo_jovem packhound javali
for q in "$@"; do
	s=$q.py; [ -f "ferramentas/criaturas/$s" ] || s=quadrupede.py
	"$BLENDER" --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$AQUI/ferramentas/criaturas/$s" -- "$ORIGEM" "$AQUI/modelos/criaturas" "$q" 2>&1 | grep -E "PRONTO|PASSADA|Error|error|line [0-9]|assert"
done
