#!/usr/bin/env bash
# Screenshot dal gioco vero (finestra sempre sopra, sennò macOS non ridisegna): un bioma alla volta col bot.
# Uscita in build/shots/. Uso: tools/shots.sh [secondi]
cd "$(dirname "$0")/.."
T=${1:-14}
mkdir -p build/shots
for b in 0 1 2 3; do
  godot --path . --always-on-top -- --bot --biome=$b --seed=$((11 + b)) --mute --fresh --shot="$PWD/build/shots/bioma$b.png" --shot-at=$T >/dev/null 2>&1
done
godot --path . --always-on-top -- --mute --fresh --shot="$PWD/build/shots/titolo.png" --shot-at=2 >/dev/null 2>&1
godot --path . --always-on-top -- --ui=wardrobe --mute --fresh --shot="$PWD/build/shots/guardaroba.png" --shot-at=2 >/dev/null 2>&1
ls build/shots
