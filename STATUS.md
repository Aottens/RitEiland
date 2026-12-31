# Status

Bijgewerkt: 31 december 2026.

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

Stap 4, nagebootst getest:

- **Nieuwe training…** (Command + N) in het hoofdvenster: bouw een training uit blokken en herhalingen.
- Per blok kies je de duur en het vermogen, in % van de FTP of in vaste watts. Een blok kan ook op- of aflopen.
- Komt een blok boven het maximum of onder 40 W, dan staat er een waarschuwing. De trainer krijgt dan de grens.
- Een ongeldig getal wordt rood. Bewaren kan pas als het klopt.
- Eigen trainingen staan bovenaan de lijst. Je kunt ze wijzigen en verwijderen. Verwijderd gaat naar de prullenmand.
- Een training met herhalingen, % FTP, vaste watts en een opbouw is in de test bewaard, opnieuw geopend en helemaal gereden.
- Mislukt het bewaren, dan blijft het oude bestand heel. Een onleesbaar bestand staat in de lijst met de reden.
- De bestanden staan in `~/Library/Application Support/RitEiland/Trainingen`. `./install` raakt ze niet aan.

Stap 5, nagebootst getest:

- Sneltoetsen tijdens een rit: Control + Option + pijl omhoog is zwaarder, pijl omlaag is lichter.
- In de test geeft 2 keer zwaarder via de sneltoetsen 10 W erbij, en het nagebootste vermogen volgt.
- Een nieuwe knop **Herstel** in het eiland zet het verschil terug naar 0 W.
- De toetsen liggen alleen tijdens een rit vast. Na de laatste seconde of na Stop komen ze vrij.
- Is een toets al bezet, dan staat dat in rood in het hoofdvenster. De andere toets en de knoppen werken dan nog.
- De toetsen staan in het hoofdvenster tijdens de rit, en in Instellingen.
- De app vraagt er geen toegankelijkheidsrechten voor.

## Loopt nu

Niets. Stap 6 is de volgende: pauze en opnieuw verbinden.

Voor de volgende sessie:

- `Ontwerp` is een training zoals je hem bewerkt, `Training` is wat er gereden wordt. `Ontwerpmap` leest en schrijft de bestanden.
- Verandert de bestandsvorm, verhoog dan `Ontwerp.versie`. Een oudere app weigert het bestand dan in plaats van het verkeerd te lezen.
- Een opbouw in een .zwo-bestand (`Warmup`, `Cooldown`, `Ramp`) geeft nog steeds een melding. De trainingsklok kan het nu wel.
- `Rijder` krijgt een `Toetsenbord` mee. In tests is dat altijd `Proeftoetsenbord`, met `druk(.zwaarder)`.
- De toetsen worden vastgelegd in `Rijder.start` en vrijgegeven in `toon` (rit klaar) en `rondAf`. In pauze blijven ze vast: schakelen in pauze geldt daarna.
- Bezet betekent: de toets staat aan in de sneltoetsen van macOS, of een andere app heeft hem exclusief. Heeft een andere app hem gewoon vastgelegd, dan komt er geen melding en krijgt RitEiland hem. Die andere app hoort hem dan volgens Apple niet tot de rit voorbij is.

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

En de test van stap 4. Die duurt 5 minuten. Heb je al een Kickr gekozen, zet hem dan aan en trap mee. Zonder gekozen trainer loopt de rit op de nagebootste.

1. Klik in het hoofdvenster op **Nieuwe training…** en geef hem de naam `Proef`.
2. Zet het eerste blok op `1:00` en 50 % FTP. Goed is: ernaast staat `98 W` bij een FTP van 195 W.
3. Klik op **Herhaling**. Zet hem op 2 keer, met `0:30` op 120 W en `0:30` op 50 % FTP. Goed is: bovenaan staat `3 min · 98 tot 120 W`.
4. Klik op **Bewaar**, sluit de app met Command + Q en open hem opnieuw. Goed is: `Proef` staat bovenaan de lijst.
5. Klik op **Start**. Goed is: het eiland toont na 1 minuut 120 W, en na 3 minuten is de training klaar.

En de test van stap 5. Die duurt 5 minuten. Heb je al een Kickr gekozen, zet hem dan aan en trap mee.

1. Kies `50min 120-135W` en klik op **Start**. Goed is: onder **Schakelen** staan twee toetsen, zonder rode tekst.
2. Start een serie, schermvullend. Druk 2 keer op Control + Option + pijl omhoog. Goed is: in het eiland staat `+10 W`, het doel is 10 W hoger, het gemeten vermogen volgt en de serie speelt door.
3. Druk 1 keer op Control + Option + pijl omlaag. Goed is: er staat `+5 W`.
4. Beweeg de muis naar het eiland en klik op **Herstel**. Goed is: `+5 W` verdwijnt en het doel is weer dat van de training.

## Nog niet getest op echte apparaten

- De sneltoetsen met een echte druk op de toetsen, ook boven een schermvullende serie. De tests sturen het bericht van macOS alleen naar zichzelf.
- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Het eiland boven een schermvullend programma. Op de Mac mini was dit niet te proberen: macOS zette het proefprogramma niet schermvullend.
- Alles met de Kickr Core en alles met echte Bluetooth: zoeken, toestemming vragen, verbinden, meten en sturen. De tests openen nooit Bluetooth.
- Of deze Kickr de cadans via FTMS of via Cycling Power geeft. De app leest allebei.
