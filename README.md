# Fronteira

RPG de ação 3D solo para Windows: cidade, floresta, combate, 10 níveis, 8 habilidades, chefe e Lycaon.

## Engine

Godot **4.8-stable** (edição padrão, sem .NET). Baixe para `.ferramentas/godot/` — a pasta não é
versionada.

## Testes

```
.ferramentas/godot/Godot_v4.8-stable_win64_console.exe --headless --path . -s testes/rodar.gd
```

Depois de criar ou alterar um arquivo com `class_name`, rode o import antes:

```
.ferramentas/godot/Godot_v4.8-stable_win64_console.exe --headless --path . --import
```

## Exportar

```
sh ferramentas/exportar.sh
```

Precisa dos modelos de exportação da Godot 4.8 instalados. Sai em `build/`: distribua a pasta inteira
(`Fronteira.exe`, `Fronteira.pck`, `CREDITOS.txt` e `licencas/`). A versão fica em `project.godot`,
`config/version`.
