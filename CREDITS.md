# Crediti degli asset

| Asset | Autore | Licenza |
|---|---|---|
| Concept, texture, quinte dipinte, panorami, copertina del titolo (`concept/`, `assets/tex`, `assets/cards`, `assets/pano`, `assets/ui`) | generati con Codex (OpenAI, image generation) su prompt di Davide (`tools/prompts.sh`, riferimenti in `concept/ref/`), poi ridotti a pixel veri con `tools/process.py` | del progetto |
| Pixel Operator e Pixel Operator 8 (font) | Jayvee Enaguas (HarvettFox96), https://notabug.org/HarvettFox96/ttf-pixeloperator | CC0 (`assets/fonts/LICENSE-PixelOperator.txt`) |

Eroe, Spettro dei Rovi, rune, icone dei potenziamenti e geometria del sentiero sono costruiti nel codice
(`scripts/hero.gd`, `scripts/wraith.gd`, `scripts/shapes.gd`, `scripts/icons.gd`, `scripts/track.gd`).
Musica (`assets/audio/*.ogg`) generata da `tools/music.py`; effetti sonori sintetizzati in `scripts/sfx.gd`.
Nessun campione o asset esterno oltre al font.

Gioco ispirato a Temple Run (2011, Imangi Studios): nessun nome, personaggio, grafica o musica del gioco originale.
Il secondo riferimento di stile (`concept/ref/stile2-chibi.png`) è servito solo per colori, ombreggiatura e livello
di dettaglio.
