#!/usr/bin/env bash
# Screenshot di ogni bioma, titolo e guardaroba dal gioco vero, senza aprire finestre (Chrome senza finestra,
# vedi tools/capture.sh). Uscita in build/shots/. Uso: tools/shots.sh [secondi di corsa]
cd "$(dirname "$0")/.."
T=${1:-10}
mkdir -p build/shots
CAPTURE_EXPORT=1 tools/capture.sh "mute&fresh&shot=build/shots/titolo.png&shot-at=2" 120
for b in 0 1 2 3; do
  tools/capture.sh "bot&mute&fresh&biome=$b&seed=$((11 + b))&shot=build/shots/bioma$b.png&shot-at=$T" 240
done
tools/capture.sh "ui=wardrobe&skin=volpe&mute&fresh&shot=build/shots/guardaroba.png&shot-at=2" 120
ls build/shots
