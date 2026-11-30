# Versioni

Inizio lavori: 2026-11-29 19:25 (lettura dei concept e dei giochi della serie, prime immagini con Codex).

| Versione | Commit | Inizio | Fine | Cosa cambia |
|---|---|---|---|---|
| v01 | d76d4f2 | 19:25 | 19:57 | Prima versione giocabile: sentiero a curve generato all'infinito, tre corsie, salto e scivolata, buchi, muretti, archi, blocchi, passerelle strette. Quattro biomi in giro (valle, montagna, caverna, ponti) con texture, quinte e panorami di Codex. Mondo 3D a 480x270 con tavolozza e retino. Eroe 3D, Spettro dei Rovi, rune, 5 potenziamenti, bottega, guardaroba con 7 skin, classifica. Musica e suoni sintetizzati. Bot e screenshot automatici. |
| v02 | 7bb2b5d | 19:57 | 20:05 | Eroe e spettro chibi: testa grande, occhioni, guance rosa, forme tonde a tre toni. Molle, schiacciamento e allungamento, ciglia, respiro. Foglio delle pose (`--herosheet`). |
| v03 | 226c237 | 20:05 | 21:12 | Personaggi in pixel art a 480x270 con tavolozza e contorno colorato di 1 pixel. Schiena dell'eroe con cappuccio a punta, corona di fiori, borsa e mantello con fodera. Immagini rigenerate con il riferimento chibi: colori saturi, felci, fiori, ninfee. Tavolozza di 118 colori. |
| v04 | 98b4701 | 21:12 | 23:00 | Cappuccio di stoffa che ricade sulle spalle, punta morbida. Spettro con mantello a brandelli e viticci di rovo. Ponti con tronchi, casse e archi di rovi. Caverna turchese con cristalli colorati, ninfee e pozze di luce. Fogliame ai bordi, fasci di luce, lucciole. |
| v05 | 9e1f8db | 23:00 | 23:05 | Lago con profondità e increspature, soffitto calmo, casse con assi e staffe, cucitura del cappuccio. Titolo e guardaroba inquadrati. Confronto dei biomi col concept (`tools/compare.sh`). |
| v06 | (questo commit) | 23:05 | 23:30 | Export web single-threaded (60 fps in tutti i biomi, anche in ipervelocità), copertina e screenshot itch, pagina itch, README, crediti. La picchiata annulla la planata del mantello. Bot più attento ai salti ravvicinati. |
| v07 | (questo commit) | 2026-11-30 09:00 | 10:00 | Pixel stabili in movimento: camera agganciata ai pixel con spostamento sub-pixel dell'immagine, eroe e spettro in strati con camere fisse sul personaggio, mipmap e griglia dei cartoncini. Opzione animazione a passi. Alberi e cascate non coprono più la vista alle curve. Lago della caverna a increspature, pino della montagna lontano, cappuccio senza la cucitura a serratura, pannelli di opzioni, bottega, pausa e fine corsa centrati (prima finivano fuori schermo). Tutte le catture senza finestre (build web in Chrome senza finestra, `tools/capture.sh`). |
