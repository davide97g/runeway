#!/usr/bin/env bash
# Strisce prima/dopo della stabilità dei pixel (cambio corsia, salto, corsa dritta), senza finestre.
# "prima" = senza aggancio ai pixel (?nostable), "dopo" = com'è il gioco. Uscita: build/stabile-*.gif e *-striscia.png
cd "$(dirname "$0")/.."
CAPTURE_EXPORT=1 tools/capture.sh "mute&fresh" 30 >/dev/null
for act in lane jump run; do
  for m in prima dopo; do
    extra=""; [ $m = prima ] && extra="&nostable"
    rm -rf build/strips/$act-$m
    tools/capture.sh "start&seed=5&mute&fresh$extra&strip=$act-$m&strip-action=$act&strip-frames=36" 300
  done
  uv run --with pillow python tools/strips.py $act-prima $act-dopo build/stabile-$act
done
uv run --with pillow --with numpy python tools/shimmer.py lane-prima lane-dopo jump-prima jump-dopo run-prima run-dopo
# Misura pulita: si corre sul posto (freeze) con la posa ferma (still), così resta solo lo sfarfallio dei pixel.
for act in lane jump; do
  for m in prima dopo; do
    extra=""; [ $m = prima ] && extra="&nostable"
    rm -rf build/strips/m-$act-$m
    tools/capture.sh "start&freeze&still&seed=5&mute&fresh$extra&strip=m-$act-$m&strip-action=$act&strip-frames=30" 300
  done
done
uv run --with pillow --with numpy python tools/shimmer.py m-lane-prima m-lane-dopo m-jump-prima m-jump-dopo
