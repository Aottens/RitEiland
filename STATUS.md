# Status

Bijgewerkt: 31 december 2026.

## Klaar

De basis:

- Swift-pakket met een kern los van vensters en Bluetooth.
- Nagebootste trainer en versnelde klok, met tests. Een rit van 60 minuten duurt in de test ongeveer 3 seconden.
- `swift run eiland-png` slaat het eiland met nep-uitsparing op als PNG.
- `./check` bouwt en test alles, hier en op GitHub.
- `main` neemt alleen wijzigingen aan waarvan de check slaagt.
- Na een merge naar `main` maakt GitHub een release met [RitEiland.pkg](https://github.com/Aottens/RitEiland/releases/latest/download/RitEiland.pkg). Het pakket is gebouwd en weer uitgepakt, maar nog nooit geïnstalleerd.
- `./install` bouwt en installeert nog steeds zelf, met een eigen certificaat. Op de Mac mini alleen met `--proef` en `--pkg` getest.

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
- De bestanden staan in `~/Library/Application Support/RitEiland/Trainingen`. Een nieuwe versie raakt ze niet aan.

Stap 5, nagebootst getest:

- Sneltoetsen tijdens een rit: Control + Option + pijl omhoog is zwaarder, pijl omlaag is lichter.
- In de test geeft 2 keer zwaarder via de sneltoetsen 10 W erbij, en het nagebootste vermogen volgt.
- Een nieuwe knop **Herstel** in het eiland zet het verschil terug naar 0 W.
- De toetsen liggen alleen tijdens een rit vast. Na de laatste seconde of na Stop komen ze vrij.
- Is een toets al bezet, dan staat dat in rood in het hoofdvenster. De andere toets en de knoppen werken dan nog.
- De toetsen staan in het hoofdvenster tijdens de rit, en in Instellingen.
- De app vraagt er geen toegankelijkheidsrechten voor.

Stap 6, nagebootst getest:

- 3 seconden niet trappen: de klok staat stil en het doel gaat naar 50 W. Weer trappen: de klok loopt en het doel is in 10 seconden terug.
- Bluetooth 10 seconden uit: de klok staat stil, de app verbindt vanzelf opnieuw en stuurt het doel opnieuw. Getest in een vast blok, in een opbouw en vlak voor een blokwissel.
- Het eiland zegt waarom de rit stilstaat: `pauze`, `niet getrapt` of `trainer weg`. Het hoofdvenster legt het uit.
- Een eigen pauze eindigt alleen met Verder. Het verschil door schakelen blijft bij elke pauze bewaard.
- De klok begint pas als je trapt. Tot dan is het doel 50 W. Een trainer die geen vermogen en geen cadans geeft, begint dus nooit.
- Stop je terwijl de trainer weg is, dan krijgt hij na het verbinden alsnog 50 W. Command + Q wacht daar hoogstens 10 seconden op.
- In te stellen: 2 tot 30 seconden, 40 tot 100 W, en 0 tot 60 seconden terug.
- Geeft de trainer geen cadans, dan telt minder dan 10 W als niet trappen.

Stap 7, nagebootst getest:

- Elke rit komt als .fit in de map `Fietsritten` in je thuismap, met begintijd, duur, vermogen en cadans.
- Dat gebeurt meteen na de laatste seconde, na Stop en na Command + Q. Het hoofdvenster toont de naam en de knop **Toon in Finder**.
- Tijdens de rit gaat elke seconde meteen naar schijf. Na een crash maakt de app bij de volgende start vanzelf de .fit.
- Een pauze staat als stilstand in het bestand. De fietstijd klopt dus. Trainer weg geeft geen 0 W, maar een gat.
- Lukt het schrijven niet, dan komt er een rode melding en loopt de rit door. De rit blijft dan in het geheugen, met een knop **Probeer opnieuw**. Staat de rit ook niet helemaal in het logboek, dan vraagt Command + Q eerst wat je wilt. Een eerdere rit wordt nooit overschreven.
- Een rit op de nagebootste trainer heet `NAGEBOOTST …`. Ook in het bestand staat `RitEiland (nagebootst)`.
- Minder dan 1 seconde gereden: geen bestand.
- Gecontroleerd met twee andere lezers, waaronder die van Garmin zelf: 60 minuten, een rit met pauze en wegvallende trainer, en een rit die na 12 seconden hard werd afgebroken. Duur, vermogen en cadans klopten.

Stap 8, hartslag, nagebootst getest:

- Instellingen heeft een deel **Hartslagmeter**: zoeken, kiezen en vergeten. De keuze blijft bewaard.
- Gemaakt voor meters die de standaarddienst van Bluetooth (`0x180D`) gebruiken en uitzenden. De berichten zijn byte voor byte nagebootst getest.
- Is hij verbonden, dan staat de hartslag van dit moment in Instellingen en in het hoofdvenster.
- Tijdens een rit staat de hartslag in het eiland en in de .fit, met het gemiddelde en de hoogste.
- Valt de hartslag weg, dan loopt de rit door. Na hoogstens 5 seconden staat er een streepje. In de .fit is het veld dan leeg. De app verbindt vanzelf opnieuw.
- Voelt de meter je huid niet, dan staat er ook een streepje.
- De rit en de trainer wachten nooit op de hartslagmeter. Zonder hartslagmeter werkt alles zoals eerst.
- Een rit op de nagebootste trainer heet `NAGEBOOTST …`, ook met een hartslagmeter erbij.

Stap 9, deel 1, schakelen met een Zwift Click van de eerste versie, nagebootst getest:

- Instellingen heeft een deel **Shifters**: zoeken, kiezen en vergeten. De keuze blijft bewaard. Er kunnen er meer tegelijk zijn.
- Plus is zwaarder, min is lichter. Dat werkt alleen tijdens een rit en gaat langs dezelfde weg als de sneltoetsen.
- Eén druk is één stap, ook als je de knop vasthoudt of als de verbinding tijdens de druk hoogstens 5 seconden wegvalt.
- Valt de Click weg, dan loopt de rit door en verbindt de app vanzelf opnieuw. De rit, de trainer en Command + Q wachten er nooit op.
- Vraagt de Click om ontgrendeling door Zwift, dan staat dat in Instellingen, met een knop **Opnieuw**. De app stopt dan met proberen. Hij gebruikt nooit de servers van Zwift.
- Zonder shifter werkt alles zoals eerst. De Click v2 komt bewust niet in de lijst.

Stap 9, deel 2, schakelen met een Zwift Play, nagebootst getest:

- De schakelknop rechts is zwaarder, links is lichter. De andere knoppen en de hendels doen niets.
- Met firmware 1 staan links en rechts apart in de lijst. Kies ze dan allebei. Met firmware 2 is het één apparaat.
- Click en Play werken ook tegelijk. Valt één kant weg, dan werkt de andere door.
- Komt dezelfde druk via twee verbindingen binnen, dan telt hij één keer.
- RitEiland leest alleen onversleutelde berichten. Volgens de meeste bronnen is dat genoeg. Zie [docs/SHIFTERS.md](docs/SHIFTERS.md).

## Loopt nu

Niets. Alle stappen uit de pitch tot en met 9 zijn gebouwd. Eerst zijn de tests van de eigenaar aan de beurt.

Voor de volgende sessie:

- `Ontwerp` is een training zoals je hem bewerkt, `Training` is wat er gereden wordt. `Ontwerpmap` leest en schrijft de bestanden.
- Verandert de bestandsvorm, verhoog dan `Ontwerp.versie`. Een oudere app weigert het bestand dan in plaats van het verkeerd te lezen.
- Een opbouw in een .zwo-bestand (`Warmup`, `Cooldown`, `Ramp`) geeft nog steeds een melding. De trainingsklok kan het nu wel.
- `Rijder` krijgt een `Toetsenbord` mee. In tests is dat altijd `Proeftoetsenbord`, met `druk(.zwaarder)`.
- De toetsen worden vastgelegd in `Rijder.start` en vrijgegeven in `toon` (rit klaar) en `rondAf`. In pauze blijven ze vast: schakelen in pauze geldt daarna.
- Bezet betekent: de toets staat aan in de sneltoetsen van macOS, of een andere app heeft hem exclusief. Heeft een andere app hem gewoon vastgelegd, dan komt er geen melding en krijgt RitEiland hem. Die andere app hoort hem dan volgens Apple niet tot de rit voorbij is.

- `Rit` beslist over elke pauze. `Rit.pauze` geeft de reden: `.zelf` gaat voor `.trainerWeg`, en die voor `.nietGetrapt`.
- `Rit.stand(op:).doel` is in pauze het doel van het blok. `Rit.doel(op:)` is wat de trainer echt krijgt. Het eiland toont dat laatste.

- `Ritspeler.speel` geeft elke 250 ms een `Ritbeeld`, ook in pauze. Duurt een opdracht aan de trainer lang, dan komt het volgende beeld later. Reken dus met de klok en tel geen beelden.
- `Ritopname` krijgt elk beeld en schrijft op een eigen wachtrij het logboek (`Ritverslag`). `Fit` maakt daar de .fit van. `Ritmap` kent de mappen en herstelt afgebroken ritten.
- Het logboek staat in `~/Library/Application Support/RitEiland/Lopende ritten` en verdwijnt zodra de .fit er staat. Het is op slot zolang de rit loopt.
- De .fit begint bij de eerste trap en eindigt bij de laatste gereden seconde. In stilstand staan er geen metingen in, zoals Garmin voorschrijft.
- `Rijder` krijgt een `Ritmap` mee. In tests is dat altijd `proefritmap()`, een tijdelijke map. Ritten horen nooit in de repo.

- Bekend: is het bewaren bij Command + Q na 10 seconden nog bezig, bijvoorbeeld door een schijf die hangt, dan sluit de app zonder te vragen (`Appregelaar.applicationShouldTerminate`). Wat in het logboek staat, wordt bij de volgende start hersteld.

Over de hartslag:

- `Hartslagmeter` houdt de verbinding vast en onthoudt de laatste meting. `Ritspeler` krijgt een functie die de hartslag meteen geeft, zonder `await`. Houd dat zo: dan kan de meter de rit nooit ophouden.
- `Hartslagmeter` stopt nooit met proberen, ook niet bij `nietGeschikt`. Een horloge kan het delen van de hartslag even uit hebben staan.
- `BluetoothRadio` en `BluetoothZoeker` krijgen een `Apparaatsoort` mee: trainer of hartslagmeter.
- `Proefhartslagmeter` is de nagebootste meter voor de tests.
- `Ritverslag.Regel.hartslag` mag ontbreken. Een ouder logboek blijft dus leesbaar en `Kop.hoogsteVersie` is nog 1.

Over de shifters:

- `Shifter` houdt de verbinding vast en meldt elke druk één keer in `stappen`. `Knopbericht` leest de bytes, `Zwiftprotocol` kent de diensten.
- `Apparatuur.beginSchakelen` geeft aan wat een druk doet. Buiten een rit is dat leeg. `Rijder.stopSchakelen` zet de sneltoetsen en de shifters samen uit.
- Wat er is ingedrukt, blijft tot 5 seconden bewaard als de verbinding wegvalt. Anders telt een vastgehouden knop na het verbinden dubbel.
- Alleen tijdens een rit stuurt de app elke 3 seconden `RideOn`. Daarbuiten mag de Click slapen, voor zijn batterij.
- `Drukfilter` haalt dezelfde druk weg als die binnen 250 ms van twee apparaten komt.
- `Proefshifter` is de nagebootste Click of Play voor de tests, met een `Soort`.
- Blijkt de echte Play alleen versleuteld te praten, dan is dat een eigen vervolgstap. Laat hem eerst uit en weer aan zetten.

## Wacht op de eigenaar

Eén test, voor stap 3. Neem de MacBook mee naar de Kickr. Dit duurt ongeveer 15 minuten.

1. Download [RitEiland.pkg](https://github.com/Aottens/RitEiland/releases/latest/download/RitEiland.pkg) en installeer het. macOS houdt het eerst tegen: zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). Goed is: RitEiland staat in de map Apps en opent.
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

En de test van stap 6, op de Kickr. Die duurt 5 minuten.

1. Kies `50min 120-135W`, klik op **Start** en trap 1 minuut. Goed is: het doel is 80 W.
2. Stop met trappen en tel tot 10. Goed is: in het eiland staat `niet getrapt`, het doel is 50 W en de resterende tijd staat stil.
3. Trap weer. Goed is: de tijd loopt, en het doel is na 10 seconden weer 80 W.
4. Zet Bluetooth op de Mac 10 seconden uit en blijf trappen. Goed is: er staat `trainer weg` en de tijd staat stil.
5. Zet Bluetooth weer aan. Goed is: binnen 20 seconden zie je je vermogen weer, en daarna gaat het doel terug naar het blok.

En de test van stap 7, na een rit op de Kickr. Die duurt 5 minuten.

1. Kies `50min 120-135W`, klik op **Start** en trap 2 minuten.
2. Klik op **Pauze**, wacht 30 seconden, klik op **Verder** en trap nog 1 minuut.
3. Klik op **Stop** en daarna op **Toon in Finder**. Goed is: er staat een .fit met de datum en tijd van nu, zonder `NAGEBOOTST` ervoor.
4. Open het bestand in een programma dat je al gebruikt voor je ritten. Goed is: ongeveer 3 minuten fietstijd, en het vermogen en de cadans die je in het eiland zag.

En de test van stap 8, met je hartslagband of horloge. Die duurt 5 minuten. Zonder gekozen trainer loopt de rit op de nagebootste.

1. Doe de band om. Gebruik je een horloge, zet daar dan het delen van je hartslag aan.
2. Open RitEiland, druk op Command + komma en klik op **Zoek hartslagmeters**. Goed is: je band of horloge staat binnen 30 seconden in de lijst.
3. Klik op **Kies**. Goed is: een groen bolletje, met `Verbonden` en je hartslag erachter.
4. Kies in het hoofdvenster `50min 120-135W` en klik op **Start**. Heb je een Kickr gekozen, trap dan mee. Goed is: in het eiland staat boven `hartslag` hetzelfde getal als op je band of horloge, met hoogstens een paar slagen verschil.
5. Doe de band af, of zet het delen uit, en wacht 30 seconden. Goed is: er staat een streepje en de resterende tijd loopt door.
6. Doe hem weer om. Goed is: binnen 30 seconden staat je hartslag er weer.
7. Klik op **Stop** en open de .fit in een programma dat je al gebruikt. Goed is: je ziet je hartslag, met een gat op de plek van stap 5.

Vertel ook welke band of welk horloge het is.

En de test van stap 9, met je Zwift Click. Die duurt 5 minuten. Zonder gekozen trainer loopt de rit op de nagebootste.

1. Sluit Zwift en Zwift Companion, ook op je telefoon.
2. Open RitEiland, druk op Command + komma, klik op **Zoek shifters** en druk op een knop van de Click. Goed is: `Zwift Click` staat binnen 30 seconden in de lijst.
3. Klik op **Kies** en druk nog een keer op een knop. Goed is: een groen bolletje met `Verbonden`.
4. Kies in het hoofdvenster `50min 120-135W` en klik op **Start**. Heb je een Kickr gekozen, trap dan mee. Staat er onderaan niet `Zwift Click: verbonden`, druk dan 1 keer om hem te wekken en wacht tot het er staat. Druk daarna 2 keer kort op +. Goed is: in het eiland staat `+10 W`.
5. Houd − 3 seconden vast. Goed is: er staat `+5 W`, dus maar één stap.
6. Schakel 3 minuten niet en druk dan 1 keer op +. Goed is: er staat meteen `+10 W`.

Gaat er iets mis, stuur dan de tekst bij de Click in Instellingen, en bij stap 6 hoeveel drukken er nodig waren.

En daarna de test met je twee Zwift Play-controllers. Die duurt 5 minuten. Werk hun firmware niet bij.

1. Sluit Zwift en Zwift Companion, ook op je telefoon. Zet beide controllers uit en weer aan.
2. Open RitEiland, druk op Command + komma, klik op **Zoek shifters** en druk op een knop van elke controller. Goed is: binnen 30 seconden staan `Zwift Play rechts` en `Zwift Play links` in de lijst, of samen als `Zwift Play`.
3. Klik bij elk op **Kies** en druk op elke controller nog een keer op een knop. Goed is: overal een groen bolletje met `Verbonden`.
4. Kies in het hoofdvenster `50min 120-135W` en klik op **Start**. Heb je een Kickr gekozen, trap dan mee. Staat er onderaan niet bij elke Play `verbonden`, druk dan op elke controller 1 keer op een andere knop om hem te wekken en wacht tot het er staat. Druk daarna 2 keer kort op de schakelknop rechts. Goed is: in het eiland staat `+10 W`.
5. Houd de schakelknop links 3 seconden vast. Goed is: er staat `+5 W`, dus maar één stap.

Staat hij als één `Zwift Play` in de lijst, druk dan ook kort op Z, op de rechter controller. Goed is: er verandert niets.

Gaat er iets mis, stuur dan de namen uit de lijst en de tekst eronder in Instellingen.

## Nog niet getest op echte apparaten

- Alles met een echte Zwift Play: zoeken, verbinden en schakelen. Ook of hij onversleuteld praat, en welke bits firmware 2 gebruikt.
- Alles met een echte Zwift Click: zoeken, verbinden, schakelen, en of hij tijdens een lange rit wakker blijft. De bronnen spreken elkaar daarover tegen.
- Alles met een echte hartslagmeter: zoeken, verbinden, meten en opnieuw verbinden. Sommige horloges krijgen na een tijd een ander nummer van macOS. Dan moet je hem opnieuw kiezen.
- Een .fit van een echte rit, en het openen in Garmin Connect, Strava of een ander programma. Er is niets naar een website gestuurd.
- Een echte stroomstoring tijdens een rit. Wel getest: het programma hard afbreken, en een logboek dat op een willekeurige plek is afgekapt.

- De sneltoetsen met een echte druk op de toetsen, ook boven een schermvullende serie. De tests sturen het bericht van macOS alleen naar zichzelf.
- Het .pkg installeren, en of de toestemming voor Bluetooth na een nieuwe versie blijft.
- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Het eiland boven een schermvullend programma. Op de Mac mini was dit niet te proberen: macOS zette het proefprogramma niet schermvullend.
- Alles met de Kickr Core en alles met echte Bluetooth: zoeken, toestemming vragen, verbinden, meten en sturen. De tests openen nooit Bluetooth.
- Hoe snel de Kickr merkt dat je stopt. Komt de cadans uit Cycling Power, dan kan de pauze pas na ongeveer 6 seconden komen. Zwijgt een verbonden trainer tijdens het rijden, dan loopt de klok door.
- Of deze Kickr de cadans via FTMS of via Cycling Power geeft. De app leest allebei.
