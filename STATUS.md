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

- Het eiland zweeft bovenaan het scherm.
- 10 seconden voor een nieuw blok staat er `straks … W`.
- Muis erop: het klapt open met Lichter, Zwaarder, Pauze en Stop.

Stap 2, nagebootst getest:

- Het hoofdvenster toont de 10 trainingen. Kies er een en klik op Start.
- Alle 10 bestanden geven de juiste duur en wattages bij een FTP van 195 W.
- Alle 10 trainingen lopen in de test helemaal door op de nagebootste trainer.
- Pauze, Stop, Lichter en Zwaarder werken op de lopende rit. In pauze is het doel 50 W.
- Een blok dat de app niet kent, geeft een melding. De training wordt dan niet geladen.

## Loopt nu

Niets. Stap 3 is de volgende: het instellingenvenster en de trainer aansturen.

Neem dit mee in stap 3, want dan is er een echte trainer:

- Stopt de app tijdens een rit (Command + Q), dan krijgt de trainer nog geen rustdoel.
- Valt de trainer kort weg tussen twee metingen, dan stuurt de app het doel niet opnieuw. Verder herstel hoort bij stap 6.
- Een nieuwe rit wacht tot de vorige klaar is met de trainer. Antwoordt de trainer niet, dan begint de rit niet. Elke opdracht aan de trainer heeft dus een tijdslimiet nodig.
- Een klik op Pauze tijdens dat wachten doet niets: de rit begint gewoon.

## Wacht op de eigenaar

Stap 1 testen op de MacBook:

1. Maak eenmalig het certificaat en draai `./install`. Zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). Goed is: de laatste regel is `KLAAR: /Applications/RitEiland.app`.
2. Open RitEiland, kies `50min 120-135W` en klik op Start. Goed is: het eiland sluit zonder kier aan op de camera-uitsparing, en geen enkele waarde valt achter de camera.
3. Start een serie, schermvullend, en kijk 10 minuten. Goed is: het eiland blijft de hele tijd zichtbaar.
4. Beweeg de muis naar het eiland en klik 2 keer op Zwaarder. Goed is: er staat `+10 W` en de serie speelt gewoon door.
5. Druk op de spatiebalk. Goed is: de serie pauzeert. De serie heeft dan de focus nog.

## Nog niet getest op echte apparaten

- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Het eiland boven een schermvullend programma. Op de Mac mini was dit niet te proberen: macOS zette het proefprogramma niet schermvullend.
- Alles met de Kickr Core. Er is nog geen Bluetooth in de app. Elke rit loopt op een nagebootste trainer.
