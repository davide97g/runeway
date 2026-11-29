#!/usr/bin/env bash
# Tutti i prompt delle immagini del gioco. Uso: tools/prompts.sh [nome...]  (senza nomi: tutte, 4 alla volta)
# Poi: uv run --with pillow --with numpy tools/process.py
cd "$(dirname "$0")"
TEX="Square 1:1 image. A seamless tileable game texture seen straight from above (orthographic, flat, no perspective, no shadows from the side), filling the whole frame edge to edge, no border, no vignette, even lighting. Chunky pixel art with big crisp square pixels, as if painted at 64x64 and upscaled."
CUT="Isolated single object centered on a perfectly flat solid pure magenta (#FF00FF) background, nothing else in the background, no ground shadow, no frame. Pixel art with crisp square pixels."
PANO="Wide panoramic landscape backdrop, 16:9, no foreground, no characters, no path, horizon at about 60% height, the scene continues off both left and right edges."
declare -A P
P[tex_stone]="$TEX Old mossy pale grey-green flagstone pavement of an ancient causeway: irregular rectangular stone slabs, thin moss and tiny grass in the cracks, soft sage and cream tones."
P[tex_wall]="$TEX Front view of an old dry-stone wall made of large pale grey stone blocks with moss on the edges and a few ivy leaves, soft sage and grey tones."
P[tex_cliff]="$TEX Front view of a tall pale grey mountain cliff rock face, vertical slabs and cracks, hanging moss and small green vines, soft light grey, sage and cream tones."
P[tex_cave]="$TEX Ancient underground temple floor of pale blue-grey stone tiles with faint carved diamond rune patterns and moss in the cracks, cool misty tones."
P[tex_planks]="$TEX Weathered wooden bridge planks running horizontally, grey-brown old wood with moss patches and small iron nails, soft muted tones."
P[tex_leaves]="$TEX Dense soft foliage of a dreamy forest tree canopy, many small sage, mint and light green leaves clusters with cream highlights."
P[pano_forest]="$PANO A vast sunlit dreamy forest valley: far misty blue-green mountains, a ruined castle on a distant peak, small floating islands in a pale sky with soft cream clouds, waterfalls on distant cliffs, sea of trees and haze below."
P[pano_mountain]="$PANO High above a sea of soft white clouds: distant pale blue mountain peaks and rocky spires rise from the clouds, a far ruined castle on one peak, bright pale sky, cream sunlight, lots of haze."
P[pano_cave]="$PANO Inside an immense mysterious crystal cavern: dark blue-green stone arches and pillars fading into mist, a calm underground lake reflecting glowing mint crystals, soft cream light from an opening far away, stalactites at the top."
P[pano_sky]="$PANO A bright pale blue sky full of soft cream clouds and many far floating islands with ruins, trees and thin waterfalls, all faded by haze, a sea of clouds below."
P[card_ruin]="$CUT A tall ruined stone castle tower and arches on top of a green mossy cliff with a waterfall falling from it, trees around, seen from far away, soft pastel."
P[card_island]="$CUT A small floating island of rock and earth with a few round sage-green trees and a little ruined stone pillar on top, rocky roots hanging below, soft pastel."
P[card_tree]="$CUT A single big dreamy round-canopy tree with a twisted trunk, soft sage and mint leaves with cream highlights."
P[card_bush]="$CUT A wide low clump of soft green bushes with small cream white flowers and ferns."
P[card_pine]="$CUT A single windswept bonsai-like mountain pine tree growing on a small mossy rock outcrop, flat layered sage-green foliage."
P[card_spire]="$CUT A tall steep pale grey rocky mountain spire with moss and small pines on its ledges, base fading into soft white clouds."
P[card_statue]="$CUT A large ancient stone statue of a hooded knight holding a sword pointing down in front of him, covered in ivy, wearing a crown of small blue flowers, standing in an arched stone niche, cool blue-grey stone."
P[card_crystals]="$CUT A cluster of large glowing mint and pale cyan crystals growing from a mossy rock, soft glow."
P[card_mushrooms]="$CUT A group of tall glowing pale mint mushrooms with cream caps and tiny sparkles, on a mossy stone."
P[card_bigisland]="$CUT A large floating mountain island with ancient stone ruins, broken columns and an arch on top, lush green trees, two thin waterfalls pouring from its edge, rocky roots hanging below, soft pastel."
P[card_ferns]="$CUT A lush clump of bright green ferns and grass tufts with a few small pink and white flowers, seen from the side."
P[card_flowers]="$CUT A small cluster of pink and white wildflowers with round green leaves and tall grass blades, seen from the side."
P[card_lilypads]="$CUT A few round green lily pads floating flat with two small white and pink water lilies, seen from slightly above, wide and low."
P[title_bg]="16:9 landscape image. Title screen illustration: seen from behind and slightly to the side, a young apprentice mage in a hooded teal cloak with a crown of small blue flowers, a brown leather satchel and a wooden staff with a glowing blue crystal, stands on an ancient mossy stone causeway looking at a vast dreamy valley with ruins, waterfalls and floating islands. Leave the upper third of the sky fairly empty and calm for a title. True pixel art look as if painted at 480x270 and upscaled with nearest neighbour."
run() { ./gen.sh "$1" "${P[$1]}"; }
NAMES=("$@"); [ ${#NAMES[@]} -eq 0 ] && NAMES=("${!P[@]}")
i=0
for n in "${NAMES[@]}"; do
  run "$n" &
  i=$((i+1)); if (( i % 5 == 0 )); then wait; fi
done
wait
