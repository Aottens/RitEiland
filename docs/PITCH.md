# Pitch: trainingsapp rond de camera van mijn MacBook

Werktitel: **RitEiland** (naam mag nog veranderen).

Dit is de openbare versie van de pitch. Persoonlijke gegevens zijn eruit, behalve de FTP. "Ik" is de eigenaar van deze repo.

## Het idee

Ik fiets binnen op een Wahoo Kickr Core en kijk daarbij een serie, schermvullend op mijn MacBook. Ik hoef geen virtuele wereld. Ik wil een training kiezen, starten en mijn waardes zien in een zwart eiland rond de camera-uitsparing.

De app stuurt de trainer in erg-modus: de app geeft een doelvermogen en de trainer regelt de weerstand.

## Het eiland

- Een zwart vlak dat naadloos aansluit op de echte uitsparing. Is er meer ruimte nodig, dan maakt de app het vlak virtueel breder.
- Links en rechts van de camera staan de waardes. In het midden staat niets, want daar zit de camera.
- Altijd zichtbaar: doelvermogen, gemeten vermogen, cadans, hartslag en resterende bloktijd.
- 10 seconden voor een nieuw blok toont het eiland het volgende vermogen.
- Heb ik zwaarder of lichter geschakeld, dan staat het verschil erbij, bijvoorbeeld `+10 W`.
- Muis erop: het eiland klapt open met Lichter, Zwaarder, Pauze en Stop.
- Het eiland blijft zichtbaar boven een schermvullende video en pakt de focus van de video niet af.
- Op een scherm zonder uitsparing, zoals dat van de Mac mini, tekent de app zelf een nep-uitsparing. Zo is het ontwerp daar ook te testen.

## Eerste versie

1. Training kiezen uit een lijst, uit .zwo-bestanden en eigen trainingen.
2. Zelf trainingen maken.
3. Apparaten kiezen in een instellingenvenster: trainer, hartslagmeter en later virtuele shifters.
4. Start, Pauze en Stop.
5. Virtueel schakelen: zwaarder of lichter maken tijdens de rit.
6. Het eiland tijdens de rit.
7. De rit bewaren als .fit.

Mijn 10 trainingen gebruiken alleen vaste blokken (`SteadyState`) van 80 tot 140 W en duren 30 tot 80 minuten. Het vermogen staat erin als deel van mijn FTP van 195 W. De FTP is instelbaar.

Niet in de eerste versie: Strava, grafieken na de rit, hellingen, ANT+, iPhone.

## Na de eerste versie: de saaiste route

Zwift en Rouvy laten je altijd iets bijzonders rijden: een beroemde klim, de Dolomieten. RitEiland doet het omgekeerde. Na de rit zoekt de app vanzelf het minst interessante stuk land ter wereld dat bij de rit past, bijvoorbeeld 40 km vlak in Mongolië. Dat gaat mee naar Strava en Garmin. Het is een grap, maar wel een die ik wil hebben.

- **Afstand:** de app schat snelheid en afstand uit het gemeten vermogen, op een vlakke weg.
- **Keuze:** uit een meegeleverde lijst met echte, saaie wegen. Zo min mogelijk hoogtemeters, bochten en dorpen. Ik kies niets zelf.
- **Past bij de rit:** een rustige duurrit gaat over de steppe, intervallen gaan heen en weer over dezelfde weg, een kort herstelritje gaat rond een parkeerplaats.
- **Resultaat:** de route als GPS-lijn in de .fit, met een droge titel. Voorbeeld: "41,3 km Gobi. 4 hoogtemeters. Eén bocht."
- **Eerlijk:** de rit staat altijd als virtuele rit in het bestand. Hij mag niet meetellen in klassementen van echte wegen.
- **De meting blijft heel:** duur, vermogen, cadans en hartslag veranderen niet door de route.

Volgorde, pas na stap 7:

1. De route in de .fit, met de hand te importeren.
2. Automatisch naar Strava. Eerst vragen, want dat koppelt een externe dienst.
3. Automatisch naar Garmin, als dat kan voor een eigen app.

Eerst uitzoeken: wat Strava en Garmin toestaan, of ze de rit als virtueel herkennen, en welke kaartgegevens in een openbare repo mogen.

## Vensters

- **Hoofdvenster:** de lijst met trainingen. Kies er een en klik op Start.
- **Instellingen:** trainer, hartslagmeter en later shifters kiezen, en zien of ze verbonden zijn. Ook FTP, stapgrootte van het schakelen en het maximum vermogen.
- De app is een gewone .app in de map Apps. Een .pkg uit de releases op GitHub zet hem daar neer.

## Trainingen maken

- Blokken, herhalingen, opbouw en afbouw.
- Per blok kies ik een percentage van mijn FTP of een vast aantal watt.
- Vaste watts passen niet in een .zwo-bestand, want dat rekent in delen van de FTP. Eigen trainingen krijgen daarom een eigen bestandsvorm. .zwo openen blijft kunnen.
- Is een blok zwaarder dan het ingestelde maximum, dan waarschuwt de app bij het maken.

## Virtueel schakelen

In erg-modus houdt de trainer het vermogen vast, dus een andere versnelling maakt het niet zwaarder. Schakelen verandert daarom het doelvermogen.

- Eén keer zwaarder is +5 W, één keer lichter is -5 W. De stapgrootte is instelbaar.
- Het verschil blijft gelden voor alle volgende blokken, tot ik het terugzet. Voorbeeld: bij +10 W wordt een blok van 120 W 130 W, en daarna een blok van 135 W 145 W.
- Een nieuwe training begint weer op 0 W verschil. Het .zwo-bestand verandert niet.
- Tijdens een pauze blijft het verschil bewaard.
- Bediening: knoppen in het eiland en sneltoetsen die ook werken als de video de focus heeft. Voorstel: Control + Option + pijl omhoog of omlaag.
- Knoppen op het stuur, zoals een Zwift Click, komen na stap 8. Zie [SHIFTERS.md](SHIFTERS.md).

## Gedrag als er iets misgaat

| Situatie | Gedrag |
|---|---|
| 3 seconden niet trappen | Klok op pauze, doel naar 50 W |
| Weer trappen | Klok loopt door, doel in 10 seconden terug naar het blok |
| Trainer valt weg | Klok op pauze, melding, opnieuw verbinden, doel opnieuw sturen |
| Hartslag valt weg | Training loopt door, streepje in het eiland |
| App crasht | Elke seconde is al opgeslagen, de .fit is daarna nog te maken |

Deze waardes zijn startwaardes en moeten instelbaar zijn. De app stuurt nooit een doel onder 40 W of boven het ingestelde maximum, ook niet na schakelen. Het maximum begint op 600 W en is instelbaar tot 1000 W.

## Twee Macs

| | Mac mini | MacBook |
|---|---|---|
| Rol | Bouwen en automatisch testen | Fietsen, en testen met uitsparing en trainer |
| Camera-uitsparing | Nee, nagebootst | Ja |
| Kickr Core | Niet nodig, nagebootst | Ja, via Bluetooth |
| Software | macOS 27, Xcode 27.3 | macOS 27, Xcode 27 met Swift 6.4 |

## Technische keuzes

- Native Mac-app in Swift, met SwiftUI voor het uiterlijk, AppKit voor het zwevende venster en CoreBluetooth voor de verbinding. Geen externe pakketten, tenzij het echt niet anders kan.
- Alleen voor macOS 27 op Apple Silicon.
- **Venster:** een `NSPanel` dat de focus niet pakt (`nonactivatingPanel`), met `canJoinAllSpaces` en `canJoinAllApplications`. Die laatste is volgens Apple bedoeld voor schermvullende apps.
- **Uitsparing:** positie en maat opvragen bij macOS via `NSScreen` (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`). Geen vaste maten in de code.
- **Trainer:** FTMS, dienst `0x1826`. Meetwaardes via `0x2AD2`, aansturing via `0x2AD9`. De Kickr Core 1 ondersteunt dit vanaf firmware 1.1.1.
- **Cadans:** uit FTMS lezen, en anders uit Cycling Power (`0x1818`). Welke van de twee deze trainer gebruikt, is nog niet bekend.
- **Hartslag:** standaard Bluetooth-dienst `0x180D`.
- **Sneltoetsen:** systeembreed, zonder extra toegankelijkheidsrechten als dat kan.
- **Klok:** tijd uit de systeemklok halen, niet door tikken te tellen.
- **Info.plist:** een tekst voor Bluetooth-toestemming (`NSBluetoothAlwaysUsageDescription`), anders werkt Bluetooth niet.

## Nodig om zelfstandig te kunnen bouwen

- Een eigen openbare repo, met deze pitch en kopieën van de 10 .zwo-bestanden.
- Xcode op de Mac mini, met bouwen en testen volledig vanaf de opdrachtregel.
- Eén opdracht die alles bouwt en test, en duidelijk goed of fout teruggeeft.
- Een **nagebootste trainer** in de app: vermogen, cadans, stoppen met trappen en wegvallende verbinding. Zonder dit kan de Mac mini bijna niets testen.
- Een versnelde klok voor tests, zodat een training van 60 minuten in enkele seconden klaar is.
- Een manier om het eiland als afbeelding op te slaan, zodat Claude het uiterlijk zelf kan bekijken.
- Een `AGENTS.md` in de repo met doel, regels, opdrachten en wat Claude niet zelf mag. `CLAUDE.md` verwijst daarnaar.
- Een vaste manier om een nieuwe versie op mijn MacBook te krijgen. Gekozen: na een merge staat er een .pkg bij de releases op GitHub. macOS geeft daarbij wel een melding over een gedownload bestand.
- Ondertekenen met steeds dezelfde identiteit. Anders kan macOS na elke versie opnieuw om Bluetooth-toestemming vragen.

## Volgorde en wanneer iets klaar is

| Stap | Wat | Klaar als | Wie test |
|---|---|---|---|
| 1 | Eiland met nepwaardes | Het 10 minuten zichtbaar blijft boven een schermvullende serie en netjes aansluit op de uitsparing | Ik, op de MacBook |
| 2 | Trainingen inlezen, trainingsklok en hoofdvenster met de lijst | Alle 10 bestanden de juiste duur en wattages geven en een nagebootste training helemaal doorloopt | Claude, op de Mac mini |
| 3 | Instellingenvenster en trainer aansturen | De trainer in de instellingen te kiezen is, en 80 en 100 W elk 3 minuten lukken, gemiddeld binnen 5 W van het doel in de laatste 2 minuten | Ik, op de Kickr |
| 4 | Trainingen maken | Een training met herhalingen, % FTP en vaste watts te maken, te bewaren en nagebootst te rijden is | Claude, daarna ik |
| 5 | Virtueel schakelen | 2 keer zwaarder het doel 10 W verhoogt, het vermogen volgt, en dit ook werkt terwijl de video schermvullend speelt | Eerst nagebootst, daarna ik |
| 6 | Pauze en opnieuw verbinden | Stoppen met trappen en 10 seconden Bluetooth uit allebei goed herstellen | Eerst nagebootst, daarna ik |
| 7 | Rit bewaren | De .fit in een ander programma opent met de juiste duur, vermogen en cadans | Claude, daarna ik |
| 8 | Hartslag, daarna shifters | De hartslag in het eiland en in de .fit staat. Shifters: eerst uitzoeken of ze zonder Zwift werken | Ik |

Stap 1 komt eerst omdat het eiland het belangrijkste is en de grootste onzekerheid heeft. Claude mag verder met een stap die geen test van mij nodig heeft, terwijl een andere stap op mijn test wacht.

## Regels voor Claude

- Zelf doen: code schrijven, bouwen, testen en vastleggen in de repo.
- Eerst vragen: iets installeren, iets openbaar maken, een externe dienst koppelen, kosten maken of de eerste versie uitbreiden.
- Nooit melden dat iets op de Kickr of rond de echte uitsparing werkt voordat ik het heb getest.
- Testverzoeken aan mij: één tegelijk, met genummerde stappen en concrete waardes.
- Schrijf zo: conclusie eerst, korte zinnen, concrete waardes, weinig vragen tegelijk.

## Code van anderen

- [Jonna](https://github.com/nielsiano/jonna) is een Swift-app met FTMS onder de MIT-licentie. Code overnemen mag als de licentietekst erbij blijft. De app is heel nieuw, dus alles zelf testen.
- [Auuki](https://github.com/dvmarinoff/Auuki) heeft de AGPL-3.0-licentie. Bruikbaar om te begrijpen hoe het werkt. Geen code overnemen, anders geldt die licentie ook voor deze app zodra ik hem deel.
- SweetWatt is een betaalde app met een vergelijkbaar idee. Naam, ontwerp en teksten niet kopiëren.

## Nog niet bekend

- Of het een Kickr Core 1 of 2 is, en welke firmware erop staat.
- Welke firmware er op mijn Zwift Click en mijn twee Zwift Play-controllers staat.
- Welke hartslagband of welk horloge ik gebruik.

Geen van deze punten houdt de basis tegen. Een betaald Apple-ontwikkelaarsaccount lijkt niet nodig voor gebruik op eigen Macs.
