# Status

Bijgewerkt: 30 december 2026.

## Klaar

De basis:

- Swift-pakket met een kern los van vensters en Bluetooth.
- Nagebootste trainer en versnelde klok, met tests. Een rit van 60 minuten duurt in de test ongeveer 3 seconden.
- `swift run eiland-png` slaat het eiland met nep-uitsparing op als PNG.
- `./check` bouwt en test alles, hier en op GitHub.
- `main` neemt alleen wijzigingen aan waarvan de check slaagt.
- `./install` en de uitleg voor het certificaat. Op de Mac mini alleen met `--proef` getest.

Stap 1, gebouwd maar nog niet goedgekeurd:

- Het eiland zweeft bovenaan het scherm, met verzonnen waardes die bewegen.
- 10 seconden voor een nieuw blok staat er `straks … W`.
- Muis erop: het klapt open met Lichter, Zwaarder, Pauze en Stop.

## Loopt nu

Niets. Stap 2 is de volgende: trainingen inlezen, de trainingsklok en het hoofdvenster met de lijst.

## Wacht op de eigenaar

Stap 1 testen op de MacBook:

1. Maak eenmalig het certificaat en draai `./install`. Zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). Goed is: de laatste regel is `KLAAR: /Applications/RitEiland.app`.
2. Open RitEiland. Goed is: het eiland sluit zonder kier aan op de camera-uitsparing, en geen enkele waarde valt achter de camera.
3. Start een serie, schermvullend, en kijk 10 minuten. Goed is: het eiland blijft de hele tijd zichtbaar.
4. Beweeg de muis naar het eiland en klik 2 keer op Zwaarder. Goed is: er staat `+10 W` en de serie speelt gewoon door.
5. Druk op de spatiebalk. Goed is: de serie pauzeert. De serie heeft dan de focus nog.

## Nog niet getest op echte apparaten

- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Het eiland boven een schermvullend programma. Op de Mac mini was dit niet te proberen: macOS zette het proefprogramma niet schermvullend.
- Alles met de Kickr Core. Er is nog geen Bluetooth in de app.
