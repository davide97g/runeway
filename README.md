# Runeway

Un gioco di "Videogiochi della mia infanzia" (dicembre 2026, un gioco al giorno). Corsa infinita nel genere di
Temple Run (2011, Imangi Studios), ma tutta sua: un piccolo apprendista mago corre su un antico sentiero sospeso,
raccoglie rune e scappa dallo Spettro dei Rovi. Stesso giro del classico, un solo mondo, niente trovate in più.
Godot 4.7, GDScript, export web single-threaded per itch.io.

## Gioco

- **Corsa**: si corre da soli. Alle curve a 90° si gira a destra o a sinistra (chi la manca cade). Tre corsie,
  salto (buchi, muretti, tronchi), scivolata (archi di viti, stalattiti, corde con gli stendardi). La velocità
  sale piano piano.
- **Lo Spettro dei Rovi** insegue: al primo inciampo (massi, casse, cristalli in una corsia) si avvicina, al secondo
  entro 8 secondi ti prende. Gli ostacoli larghi (buchi, muretti, archi) fanno finire la corsa subito.
- **Rune**: la moneta del gioco. Punteggio = metri + 10 per runa. Le rune avanzate vanno in tasca.
- **Quattro biomi in giro continuo**, con nebbia, panorama e musica che sfumano:
  1. Valle delle Rovine: strada rialzata, rovine, cascate, isole sospese.
  2. Sentiero dei Venti: parete di roccia, scale, stendardi e mare di nubi.
  3. Caverna dei Cristalli: statue di cavalieri nelle nicchie, cristalli colorati, lago turchese con le ninfee.
  4. Ponti Sospesi: assi di legno tra isole volanti, assi mancanti, anelli runici.
- **Potenziamenti** sul sentiero (icona, barra del tempo, effetto e suono propri):
  - Calamita: le rune volano all'eroe.
  - Invincibilità: bolla runica, gli ostacoli si rompono.
  - Ipervelocità: velocità x2,3, curve e ostacoli da soli, linee di velocità.
  - Rune x2.
  - Mantello del vento: doppio salto e planata.
- **Bottega**: si allungano le durate dei potenziamenti (5 livelli). Si compra lo Slancio iniziale (parti in
  ipervelocità, tasto E).
- **Guardaroba**: 7 skin con le rune (Apprendista, Ramingo d'autunno, Mago delle stelle, Custode della brina,
  Druido del rovo, Cappuccio di volpe, Cavaliere d'oro). Cambiano colori e accessori del modello: corona, orecchie,
  coda, cristallo, scia.
- **Classifica della serie** (`scripts/scores.gd`, gioco `runeway`): sul web, a ogni fine corsa. Il nick è facoltativo
  (Opzioni) e la classifica pubblica è anonima.
- **Salvataggio** in `user://runeway.save`: rune, record, skin, potenziamenti, opzioni.

## Comandi

- Tastiera:
  - Frecce / WASD: curve e corsie.
  - Spazio / su: salto.
  - Giù: scivolata (in aria, picchiata).
  - E: slancio.
  - P / Esc: pausa.
  - M: audio.
- Touch: swipe nelle quattro direzioni.
- Gamepad: croce o levetta, A salta, B scivola, Y slancio, Start pausa.

## Come è fatto

- **Mondo 3D a 480x270** (SubViewport) ingrandito a pixel netti. Post-processo (`shaders/post.gdshader`): tavolozza di
  118 colori presa dal concept e dal riferimento chibi (`tools/palette.py`), più un retino ordinato leggero.
- **Personaggi** (eroe e spettro) in uno strato a parte, sempre a 480x270, che condivide il mondo. Hanno contorno
  colorato di 1 pixel, tavolozza e luce a tre toni (`shaders/chars.gdshader`, `shaders/toon.gdshader`).
- **L'eroe** (`scripts/hero.gd`) è un modello chibi fatto di sfere, capsule e forme morbide (`scripts/shapes.gd`):
  - cappuccio di stoffa che ricade sulle spalle con la punta che ciondola;
  - corona di fiori;
  - mantello a tre toni con la fodera (`shaders/cloth.gdshader`).
  - Animazione nel codice: molle, schiacciamento e allungamento, battito di ciglia, respiro.
- **Lo spettro**: `scripts/wraith.gd`.
- **Il sentiero** (`scripts/track.gd`):
  - rettilinei tra curve a 90°, solo verso nord, est e ovest, così non si sovrappone mai;
  - generato davanti al giocatore e buttato dietro;
  - mesh con le texture in pixel art; quinte dipinte su cartoncini a profondità vere, che si avvicinano mentre corri.
- **Ambiente** (`scripts/world.gd`): panorama su un cilindro attorno alla camera, piano di chiome, nubi o lago,
  nebbia e luce per bioma.
- **Gioco** (`scripts/game.gd`): corsa, collisioni nelle coordinate del sentiero, poteri, spettro, camera, bot.
  `scripts/ui.gd` è l'interfaccia, `scripts/main.gd` collega tutto (input, screenshot, prove).
- **Musica** generata da `tools/music.py`: arpa, liuto, flauto, tappeto, tamburo a cornice, campanelle; un giro per
  bioma e uno per il titolo. Gli effetti sono sintetizzati all'avvio (`scripts/sfx.gd`).
- **Immagini** con Codex: prompt in `tools/prompts.sh`, generazione con `tools/gen.sh`. `tools/process.py` le passa
  ai pixel veri: magenta trasparente, griglia nativa, tavolozza, texture ripetibili, panorami cuciti.

```sh
godot --path .                                                   # gioca
godot --headless --path . -- --bot --fast --mute --quit-after=300   # il bot corre da solo (riassunto in console)
godot --headless --path . -- --bot --fast --mute --runs=7 --quit-after=900   # 7 corse, una skin per corsa
godot --headless --path . -- --test --bot --fast --mute --quit-after=90      # prova i 5 potenziamenti
godot --path . --always-on-top -- --herosheet=build/eroe.png [--skin=volpe] [--wraith]   # foglio delle pose
tools/shots.sh; tools/compare.sh                                 # screenshot dei biomi e confronto col concept
mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
itch/shots.sh                                                    # copertina e screenshot itch (agent-browser)
tools/prompts.sh [nome...] && uv run --with pillow --with numpy python tools/process.py   # rigenera le immagini
uv run --with numpy python tools/music.py                        # rigenera la musica
```

Parametri (riga di comando dopo `--` o nell'URL web):
- `bot`, `fast` + `speed=`, `mute`, `fresh` (senza salvataggio)
- `seed=`, `biome=0..3`, `skin=`, `power=`, `start`, `test`, `runs=`
- `quit-after=`, `shot=` + `shot-at=`, `stumble`
- `ui=wardrobe|shop|options`, `cover`, `herosheet=`, `wraith`, `fps`, `quality=0..1`, `bank=`

Storia delle versioni in `VERSIONI.md`, pagina itch in `itch/page.md`, crediti in `CREDITS.md`.
