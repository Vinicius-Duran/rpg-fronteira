#!/bin/sh
# Refaz modelos/criaturas/*.glb. Uso: ferramentas/criaturas/gerar.sh [nome ...]; sem nome, todos.
# Os .blend baixados não são de confiança: sempre sem scripts deles, e nada nosso mora na pasta deles.
cd "$(dirname "$0")/../.." || exit 1
BLENDER="${BLENDER:-D:/dev/rpg-fronteira/.ferramentas/blender/blender-4.5.18-windows-x64/blender.exe}"
ORIGEM="${ORIGEM:-D:/dev/rpg-fronteira/.ferramentas/modelos-baixados/parte-3}"
mkdir -p modelos/criaturas
AQUI="$(cygpath -m "$PWD" 2>/dev/null || pwd)"
[ $# -gt 0 ] || set -- redcap lobo_jovem packhound javali pantera tigre slime_verde mantis serpente goblin_1 goblin_2 goblin_3 bruto_1 bruto_2 rei_goblin
for q in "$@"; do
	case $q in lobo_jovem|packhound) s=quadrupede.py ;; pantera|tigre) s=felino.py ;; goblin_*|bruto_*) s=goblins.py ;; *) s=$q.py ;; esac
	"$BLENDER" --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$AQUI/ferramentas/criaturas/$s" -- "$ORIGEM" "$AQUI/modelos/criaturas" "$q" 2>&1 | grep -E "PRONTO|PASSADA|Error|error|line [0-9]|assert"
done
