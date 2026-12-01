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
  Druido del rovo, Cappuccio di volpe, Cavaliere d'oro). Cambiano la sfumatura del cubetto, la scia e un
  accessorio: foglia d'acero, cappello di stelle, corona di ghiaccio, germoglio, orecchie e coda di volpe, elmo
  col pennacchio. Il cristallo in testa c'è sempre.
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

- **Stile vinile giocattolo** (prototipo approvato in `../runeway-toy`, concept in `concept/toy/`): tutto è fatto
  di cubi arrotondati, sfere, coni morbidi, gemme a facce e anelli di plastica con la sfumatura di colore nei
  vertici (`scripts/kit.gd`). Shader unico `shaders/toy.gdshader`: luce che avvolge, riflesso caldo sul bordo,
  ondeggiamento del fogliame, rune che girano e saltellano nella MultiMesh, e un retino che fa sparire piano le
  cose che arrivano addosso alla camera (archi, rami, muretti; non eroe e spettro).
- **Render**: 3D alla risoluzione vera della finestra, renderer Compatibility (va sul web), MSAA 2x, ombre morbide
  del sole, nebbia, bagliore, colori più saturi (`scripts/world.gd`). L'interfaccia è disegnata su 480x270 e
  ingrandita dallo stretch `canvas_items` (testo nitido a ogni misura). Il 3D si disegna al massimo a ~2,2
  milioni di pixel (`_res_scale` in `main.gd`): sui Retina il canvas sarebbe 7 MP.
- **Niente scatti**: musica ed effetti registrati come campioni all'avvio; i 5 brani partono insieme sul titolo e
  al cambio di bioma si sfumano solo i volumi (avviarne uno a metà corsa costava 30–75 ms); la luce del cristallo
  illumina solo l'eroe (strato 2: sul resto faceva compilare shader nuovi, scatti da 110–185 ms); righe dei poteri nell'HUD fatte una volta sola, font rasterizzato a tutte le misure nei primi
  fotogrammi, lago, nuvole e arie sempre presenti, shader speciali ed effetti dei poteri disegnati all'avvio,
  musica del bioma avviata 0,3 s dopo la curva. Qualità bassa (Opzioni): niente MSAA,
  ombre e bagliore, 3D al 75%, meno nuvole, particelle e animaletti.
- **Il sentiero** (`scripts/track.gd`):
  - rettilinei tra curve a 90°, solo verso nord, est e ovest, così non si sovrappone mai;
  - generato davanti al giocatore e buttato dietro; la generazione (ostacoli, rune, potenziamenti) usa solo il
    suo generatore, le decorazioni uno per pezzo;
  - costruito a pezzi di 12 m in una coda di lavori con al massimo 3 ms per fotogramma (niente scatti); i pezzi
    fermi diventano una mesh sola per materiale (`Kit.Merge`), le cose vive sono nodi leggeri animati solo vicino
    al giocatore (pulcini, rane, uccellini, isole che galleggiano, anelli e medaglioni che girano, schiuma).
  - Ogni ostacolo ha la stessa geometria di gioco di prima e un modello giocattolo: tronco, arco di viti,
    corda con le bandierine, stalattiti, casse, massi, cristalli, buchi e assi mancanti.
- **Ambiente** (`scripts/world.gd`): cielo a sfumatura, nebbia, sole e luce di riempimento per bioma con la
  dissolvenza; mare di nuvole (MultiMesh che si ripete a celle) o lago turchese; aria per bioma (petali, neve,
  lucciole, foglie), farfalle e uccellini attorno alla camera.
- **L'eroe** (`scripts/hero.gd`): cubetto di vinile con il cristallo in testa (che fa un po' di luce), occhi
  incavati, braccine e piedini a salsicciotto, un accessorio per skin. Animazione a molle (`Kit.Spring`):
  falcata, schiacciamento, cristallo e accessorio in ritardo, ciglia, salto con anticipo, atterraggio con lo
  sbuffo, scivolata, planata col mantellino del vento, inciampo, caduta, presa, respiro da fermo.
- **Lo spettro** (`scripts/wraith.gd`): cubo viola con i denti storti che masticano e le corna di rovo.
- **Oggetti** (`scripts/props.gd`, `scripts/fx.gd`): runa, potenziamenti, animaletti, nuvole; bolla iridescente,
  cascate, lago, scintille, pop della runa presa. Le icone dell'interfaccia sono gli stessi giocattoli 3D
  fotografati una volta in piccole SubViewport (`scripts/icons.gd`).
- **Gioco** (`scripts/game.gd`): corsa, collisioni nelle coordinate del sentiero, poteri, spettro, camera, bot.
  `scripts/ui.gd` è l'interfaccia (font Lilita One, pannelli e bottoni tondi), `scripts/main.gd` collega tutto
  (input, velo per spettro vicino e ipervelocità, screenshot, prove).
- **Musica** generata da `tools/music.py`: arpa, liuto, flauto, tappeto, tamburo a cornice, campanelle; un giro per
  bioma e uno per il titolo. Gli effetti sono sintetizzati all'avvio (`scripts/sfx.gd`).

```sh
godot --path .                                                   # gioca
godot --headless --path . -- --bot --fast --mute --quit-after=300   # il bot corre da solo (riassunto in console)
godot --headless --path . -- --bot --fast --mute --runs=7 --quit-after=900   # 7 corse, una skin per corsa
godot --headless --path . -- --test --bot --fast --mute --quit-after=90      # prova i 5 potenziamenti
mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
```

Le catture (screenshot, fogli delle pose) non aprono finestre: il gioco gira nella build web dentro
Chrome senza finestra (agent-browser) e manda le immagini a `tools/capture_server.py`, che le scrive in `build/`.
(Una finestra fuori schermo non basta su macOS: viene riportata sullo schermo, e ridotta a icona smette di disegnare.)

```sh
tools/capture.sh "herosheet=build/eroe.png&mute&fresh"           # foglio delle pose (anche &skin=volpe, &wraith)
tools/capture.sh "herosheet=build/skin.png&mute&fresh&skins"     # tutte le skin
tools/shots.sh; tools/compare.sh                                 # biomi, titolo, guardaroba e confronto col concept
itch/shots.sh                                                    # copertina e screenshot itch
uv run --with numpy python tools/music.py                        # rigenera la musica
```

Parametri (riga di comando dopo `--` o nell'URL web):
- `bot`, `fast` + `speed=`, `mute`, `fresh` (senza salvataggio)
- `seed=`, `biome=0..3`, `skin=`, `power=`, `start`, `test`, `runs=`
- `quit-after=`, `shot=` + `shot-at=`, `stumble`, `freeze`, `anim=0..1`
- `ui=wardrobe|shop|options`, `cover`, `herosheet=` (+ `skins`, `wraith`), `fps` (fps, frame peggiore, lavori in
  coda), `prof` (stampa ogni fotogramma sopra 20 ms con i tempi di lavori, fisica, vita ed eventi), `noglow`,
  `noshadow`, `quality=0..1`, `bank=`

Storia delle versioni in `VERSIONI.md`, pagina itch in `itch/page.md`, crediti in `CREDITS.md`.
