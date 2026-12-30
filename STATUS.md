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

Stap 3, nagebootst getest:

- Het instellingenvenster (Command + komma): trainer zoeken en kiezen, FTP, stap bij schakelen en maximum vermogen. Alles blijft bewaard.
- De app stuurt een trainer aan via Bluetooth (FTMS). De berichten volgen de officiële standaard en zijn byte voor byte getest.
- Zonder gekozen trainer loopt een rit op de nagebootste trainer. Beide vensters zeggen dat.
- Is de gekozen trainer er niet, dan begint de rit niet en komt er een melding.
- Elke opdracht aan de trainer duurt hoogstens 3 seconden. Verbinden duurt hoogstens 15 seconden.
- Valt de trainer weg, dan verbindt de app opnieuw en stuurt het doel opnieuw.
- Command + Q stuurt eerst het rustdoel van 50 W. De app wacht daar hoogstens 10 seconden op.
- Pauze tijdens het wachten op de trainer werkt: de rit begint dan in pauze.
- De trainertest: 80 en 100 W, elk 3 minuten. Daarna staat er per blok of het gemiddelde binnen 5 W van het doel zit.

## Loopt nu

Niets. Stap 4 is de volgende: zelf trainingen maken.

Neem dit mee in stap 6 (pauze en opnieuw verbinden):

- Valt de trainer weg, dan loopt de trainingsklok nog door.
- Stop je een rit terwijl de trainer weg is, dan krijgt hij na het opnieuw verbinden geen rustdoel.

## Wacht op de eigenaar

Eén test, voor stap 3. Neem de MacBook mee naar de Kickr. Dit duurt ongeveer 15 minuten.

1. Maak eenmalig het certificaat en draai `./install`. Zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). Goed is: de laatste regel is `KLAAR: /Applications/RitEiland.app`.
2. Sluit andere apps die de trainer gebruiken, ook op je telefoon. Zet de Kickr aan en trap even.
3. Open RitEiland, druk op Command + komma en klik op **Zoek trainers**. Vraagt macOS om Bluetooth? Klik op **Sta toe**. Goed is: je Kickr staat in de lijst.
4. Klik op **Kies**. Goed is: een groen bolletje met `Verbonden`.
5. Kies in het hoofdvenster **Trainertest**, onderaan de lijst, en klik op **Start**. Trap 6 minuten rustig door en schakel niet. Goed is: het eiland toont je vermogen en cadans.
6. Lees daarna de uitslag in het hoofdvenster. Goed is: 80 W tussen 75 en 85 W, en 100 W tussen 95 en 105 W, allebei met een groen vinkje.

Stuur de twee gemiddeldes door, en of je cadans zag. Gaat er iets mis, stuur dan de tekst bij de trainer in Instellingen.

Daarna wacht nog de test van stap 1:

1. Kies `50min 120-135W` en klik op Start. Goed is: het eiland sluit zonder kier aan op de camera-uitsparing, en geen enkele waarde valt achter de camera.
2. Start een serie, schermvullend, en kijk 10 minuten. Goed is: het eiland blijft de hele tijd zichtbaar.
3. Beweeg de muis naar het eiland en klik 2 keer op Zwaarder. Goed is: er staat `+10 W` en de serie speelt gewoon door.
4. Druk op de spatiebalk. Goed is: de serie pauzeert. De serie heeft dan de focus nog.

## Nog niet getest op echte apparaten

- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Het eiland boven een schermvullend programma. Op de Mac mini was dit niet te proberen: macOS zette het proefprogramma niet schermvullend.
- Alles met de Kickr Core en alles met echte Bluetooth: zoeken, toestemming vragen, verbinden, meten en sturen. De tests openen nooit Bluetooth.
- Of deze Kickr de cadans via FTMS of via Cycling Power geeft. De app leest allebei.
