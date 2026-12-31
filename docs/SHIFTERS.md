# Knoppen op het stuur, zonder Zwift

Uitgezocht op 31 december 2026. Alles komt van anderen. Op een echt apparaat is nog niets geprobeerd.

## Besluit en stand

De eigenaar heeft een Zwift Click van de eerste versie en twee Zwift Play-controllers, kent het bezwaar uit de voorwaarden van Zwift en wil ze toch gebruiken.

- **Zwift Click, eerste versie:** gebouwd, alleen nagebootst getest. Zie hieronder.
- **Zwift Play, links en rechts:** gebouwd, alleen nagebootst getest. Zie hieronder.
- **Zwift Click v2:** komt er niet bij.
- Ontgrendelen via de servers van Zwift doet RitEiland nooit, en het vraagt nooit om een Zwift-wachtwoord.

De rest van dit stuk is het onderzoek van voor dit besluit.

## Hoe RitEiland met de eerste Click praat

Alle kenmerken eindigen op `-19ca-4651-86e5-fa29dcdd09d1`.

| Stap | Wat |
|---|---|
| Vinden | Fabrikant `0x094A`, daarna soort `9`. Soort `10` en `11` zijn de v2 en worden overgeslagen [7][13] |
| Aanmelden | Op `00000002` (knoppen) en `00000004` (antwoorden). Dienst `00000001`, of `FC82` bij nieuwere apparaten |
| Aanzetten | Schrijf `RideOn` op `00000003`. Het antwoord begint ook met `RideOn` [13][14][16] |
| Knoppen | `37 08 pp 10 mm`: veld 1 is plus, veld 2 is min. 0 is ingedrukt, 1 is los [6][13][16] |
| Rust | `15` en `19` zeggen niets over de knoppen |
| Wakker houden | Tijdens een rit elke 3 seconden `RideOn` [6] |
| Ontgrendelen | Begint het antwoord met `FF`, dan stopt RitEiland met een melding [6] |

Keuzes waar de bronnen verschillen:

- Click2keyboard schrijft `RideOn 02 03` en daarna `00 08 00` en `00 08 10` [6]. Een eigenaar van de eerste Click zag dat alleen `RideOn` genoeg is, en dat de knoppen dan zonder versleuteling binnenkomen [16]. RitEiland doet dat laatste.
- Volgens click2keyboard houdt `RideOn` de Click wakker [6]. Bij de v2 hielp dat volgens een meting niet [15]. Slaapt hij toch, dan wekt de eerste druk hem alleen. RitEiland verbindt dan opnieuw en de volgende druk telt.
- Heel oude firmware van de Click versleutelt misschien [14]. RitEiland kan dat niet lezen. Na 10 onleesbare berichten zegt Instellingen dat.
- Valt de verbinding weg terwijl je drukt, en is de knop binnen 5 seconden weer ingedrukt te zien, dan telt dat als dezelfde druk. Laat je in die tijd los en druk je opnieuw, dan gaat die ene druk verloren. Houd je langer dan 5 seconden vast terwijl hij weg is, dan telt het als twee.

Er is geen code van anderen overgenomen, alleen de beschrijving van de berichten.

## Hoe RitEiland met de Zwift Play praat

Vinden, aanmelden, `RideOn` en wakker houden gaan zoals bij de Click. De schakelknop rechts is zwaarder, links is lichter. De andere knoppen en de hendels doen niets.

| | Firmware 1 | Firmware 2 |
|---|---|---|
| Soort na `0x094A` | `2` is rechts, `3` is links [7][13] | `14`, links en rechts samen [13][17] |
| In Instellingen | `Zwift Play rechts` en `Zwift Play links`, kies ze allebei | `Zwift Play` |
| Knoppen | `07`: veld 1 is de kant (0 rechts, 1 links), veld 7 is de schakelknop [7] | `23`: veld 1 heeft 1 bit per knop [7][13] |
| Ingedrukt | 0 | 0 |

**Welke bits bij firmware 2.** De bronnen verschillen. Drie projecten gebruiken `0x100` of `0x200` voor links en `0x1000` of `0x2000` voor rechts [6][13][14]. Makinolo noemt in 2024 bij de Ride `0x200` en `0x400`, en `0x2000` en `0x4000` [7]. RitEiland neemt de eerste indeling. Van `0x100` en `0x1000` staan er opgevangen bytes van een Click v2 in [13], niet van een Play. Klopt de indeling van Makinolo, dan schakelen Z en de aan/uit-knop links ook, en werkt een deel van de schakelknoppen niet.

**Dubbele drukken.** Bij apparaten met dit bericht kan de ene kant ook de knoppen van de andere doorgeven. Komt dezelfde stap binnen 250 ms van twee apparaten, dan telt hij één keer. Dat heeft twee grenzen. Druk je binnen 250 ms op twee apparaten dezelfde kant op, dan telt dat als één stap. En houd je een knop vast terwijl de andere kant opnieuw verbindt, dan kan die ene druk twee keer tellen.

**Is versleuteling nodig?** Waarschijnlijk niet, dus RitEiland kan het niet.

- Vraag je met alleen `RideOn` om verbinding, dan stuurde een echte Play zijn knoppen onversleuteld. Hij moest daarvoor eerst gereset worden [16]. Waarschijnlijk is dat uit en weer aan, maar dat staat er niet bij. Zwift noemt ook een harde reset: de aan/uit-knop 30 seconden ingedrukt houden [20]. Zwift-play-remote schrijft hetzelfde [13].
- Firmware 2 gebruikt het bericht van de Ride. Volgens Makinolo versleutelt Zwift dat niet meer [7].
- Twee projecten spreken dit tegen: volgens hen stuurt de Play, of een deel van de firmware, alleen versleutelde knoppen [18][19]. De broncode van het eerste project is niet meer te vinden. Het tweede is naar eigen zeggen nog niet op een echt apparaat geprobeerd.
- Klopt dat laatste voor deze Play, dan zegt Instellingen dat de berichten onleesbaar zijn, of dat hij niet antwoordt. Versleuteling is dan een vervolgstap.

**Firmware bijwerken: liever niet.** Zwift heeft versie 2.0.1 van de Play gepauzeerd [17], en meerdere eigenaren melden dat het bijwerken blijft hangen of dat de controller daarna niet meer werkt [20]. RitEiland raadt het voor de Play dus niet aan.

## Conclusie van het onderzoek

- **Een Zwift Click werkt technisch zonder Zwift**, volgens makers van andere apps. De eerste versie is het eenvoudigst. Bij de tweede versie zit er een slot op de linker knop.
- **De voorwaarden van Zwift verbieden het** om de beveiliging of firmware van een verbonden apparaat na te bouwen of te omzeilen, ook voor gebruik met een andere app. Dat is het grootste bezwaar. Of dat ook geldt zonder Zwift-account, is niet zeker.
- **Koop er geen voor RitEiland.** Schakelen kan al met de knoppen in het eiland en met de sneltoetsen.
- **Wil je toch iets op het stuur:** een los Bluetooth-toetsenbordje dat zelf Control + Option + pijl omhoog en omlaag kan sturen. Daar hoeft niets voor gebouwd te worden. Dit is nog niet geprobeerd.

## Welke Click is het?

| | Eerste versie | Click v2 |
|---|---|---|
| Uiterlijk | 1 blokje met + en − | 2 blokjes met elk 5 knoppen |
| Ontgrendelen via Zwift | Volgens BikeControl niet nodig [1] | Rechts niet [4][5]. Links: de bronnen spreken elkaar tegen |
| Versleuteling van de knoppen | Volgens BikeControl niet [1], volgens Makinolo vroeger wel [7] | Nee [3], op het ontgrendelen na |
| Oordeel | Kan waarschijnlijk | Alleen rechts kan misschien |

Rechts op de v2 zitten 5 knoppen, waaronder + en B. BikeControl gebruikt + voor zwaarder en B voor lichter [4]. Volgens BikeControl is de rechter kant alleen genoeg, zonder onderbrekingen. Zwiftboard spreekt dat tegen: is de linker uit, dan valt de rechter ongeveer 65 seconden na de laatste druk weg en verbindt daarna opnieuw [5]. In erg-modus schakel je soms minuten niet, dus dat telt.

## Hoe het bericht eruitziet

Uit openbare beschrijvingen van anderen, niet van Zwift zelf:

- De knop is te vinden via Bluetooth. De v2 zendt dienst `FC82` uit [2][3]. Na het verbinden gebruikt zwiftboard de lange dienst `00000001-19ca-4651-86e5-fa29dcdd09d1` [5].
- De app schrijft eerst de tekst `RideOn`. De knop antwoordt daar ook mee [3]. Drie projecten sturen er nog extra bytes achteraan [2][5][6].
- Daarna komt er een bericht per druk. Bij de eerste versie begint dat met `0x37`, bij de v2 met `0x23` [6]. Bij de v2 is elke knop één bit, en een 0 betekent ingedrukt [2][3].
- Drie projecten sturen elke 3 seconden opnieuw `RideOn` [2][5][6]. Volgens één daarvan valt de knop anders na ongeveer een minuut in slaap [6]. Een vierde had dat in een test van 105 seconden niet nodig [3].
- De knop praat met één app tegelijk. Zwift en Zwift Companion moeten dus dicht zijn [2].

De oudere Zwift Play gebruikte wel versleuteling. Volgens Makinolo gold dat vroeger ook voor de Click, en gebruikte Zwift het bij de nieuwere Ride niet meer [7]. Click2keyboard raadt bij een vraag om versleuteling aan om de knop één keer met de app van Zwift te koppelen [6].

## Het slot op de linker knop van de v2

De bronnen zijn het niet eens:

- Volgens zwiftboard werkt links alleen na een tijdelijke ontgrendeling door de servers van Zwift, met je Zwift-account [5].
- Volgens BikeControl duurt die ontgrendeling ongeveer 24 uur. Zonder ontgrendeling herstart die app de linker knop ongeveer elke minuut, en gaan er 1 tot 2 seconden drukken verloren [4].
- Volgens click-bridge vraagt links wel om een antwoord, maar bleef hij in hun test op macOS ook zonder antwoord werken [2].
- Smart-trainer meldt op macOS ook geen ontgrendeling, met waarschijnlijk de linker knop [3].

De laatste twee schrijven niet of de knoppen kort daarvoor met Zwift waren ontgrendeld. Dat kan het verschil verklaren.

BikeControl waarschuwt dat nieuwe firmware dit kan veranderen [4].

## Wat mag

Dit is geen juridisch advies.

- **Voorwaarden van Zwift**, bijgewerkt op 3 december 2026, artikel 2c en 5, punt viii en ix [8]. Verboden zijn het ontleden, wijzigen en omzeilen van de beveiliging, firmware en software van apparaten die met Zwift verbonden zijn, ook om ze met een andere app te laten werken. Zwift mag je account dan opschorten of beëindigen. Of dit ook geldt als je nooit een account had, heb ik niet kunnen vaststellen.
- **Europese richtlijn 2009/24/EG** [9]. Je mag bestuderen hoe een programma werkt dat je mag gebruiken, en een contract kan dat niet verbieden (artikel 5 en 8). Code terugvertalen mag alleen onder voorwaarden, als dat onmisbaar is om programma's te laten samenwerken (artikel 6). Ik lees daar geen vrijbrief in om een slot te omzeilen.
- **Ontgrendelen via de servers van Zwift doen we niet.** Dat vraagt je wachtwoord, koppelt een externe dienst en omzeilt een beveiliging.

Code van anderen:

| Bron | Licentie | Code overnemen |
|---|---|---|
| click-bridge, click2keyboard, zwiftboard, Jonna | MIT | Mag, met de licentietekst erbij |
| OpenBikeControl, het protocol | MIT | Mag, met de licentietekst erbij |
| BikeControl, de app | Eigen licentie, niet commercieel | Nee |
| qdomyos-zwift | GPL-3.0 | Nee, dan geldt die licentie ook voor RitEiland |
| zwiftplay, smart-trainer | Geen licentie gevonden | Nee |
| Auuki | AGPL-3.0 | Nooit. Niet geopend voor dit onderzoek |

De licentie van een project zegt niets over de voorwaarden van Zwift.

## Andere knoppen

- **Bluetooth-toetsenbordje.** Voor macOS is dat een gewoon toetsenbord. Kan het Control + Option + pijl sturen, dan zou het met de bestaande sneltoetsen moeten werken. Let op: een afstandsbediening die alleen volume of afspelen stuurt, werkt niet.
- **OpenBikeControl.** Een open protocol, gemaakt om door andere apps gebruikt te worden, met vaste berichten voor zwaarder en lichter [10]. Het bezwaar van Zwift speelt hier niet. De site noemt maar één apparaat dat het zelf spreekt: de Stages SB200, een hele fiets [12].
- **De app BikeControl.** Die draait op macOS, leest de Click en kan toetsen sturen [11]. Misschien kan hij onze sneltoetsen bedienen. Hij is betaald na een proefperiode, en het bezwaar van Zwift kan blijven gelden. Niet verder uitgezocht.
- **Shimano Di2, SRAM AXS, CYCPLUS BC2 en andere.** BikeControl ondersteunt ze [11]. Een openbare beschrijving door de makers heb ik niet gevonden. Niet verder uitgezocht.

## Advies

1. Rijd eerst met de sneltoetsen en de knoppen in het eiland. Mis je niets, dan is dit klaar.
2. Heb je al een Click, vertel dan welke. Beslis daarna of je het bezwaar van de voorwaarden aanvaardt.
   - Eerste versie: een kleine proef is zinvol.
   - v2: eerst meten of de rechter knop alleen verbonden blijft, zonder ontgrendelen. Zo niet, dan stoppen.
3. Heb je er geen, koop er dan geen. Probeer eerder een Bluetooth-toetsenbordje.

Dit advies is ingehaald door het besluit bovenaan.

## Niet zeker

- Bijna alles over de Click komt van makers van andere apps, niet van Zwift.
- Of de eerste versie op een Mac werkt. BikeControl zegt van wel [1]. Een beschreven test op een Mac heb ik niet gevonden. De bytes komen uit click2keyboard, dat alleen op Windows draait [6].
- Of de rechter knop van de v2 echt zonder de linker kan.
- Niemand schrijft op hoe stabiel de verbinding is tijdens een rit van een uur.
- Niets hiervan is met RitEiland op een echt apparaat geprobeerd.

## Bronnen

Alle gelezen op 31 december 2026.

1. [BikeControl over de eerste Click](https://bikecontrol.app/controller-zwift-click/)
2. [click-bridge](https://github.com/MelvinTwoZero/click-bridge), Click v2 op macOS
3. [smart-trainer, wijziging 88](https://github.com/mighelone/smart-trainer/pull/88), Click v2 op macOS
4. [BikeControl over de Click v2](https://bikecontrol.app/blog/zwift-click-v2-with-other-trainer-apps/)
5. [zwiftboard](https://github.com/thomaschampagne/zwiftboard), Click v2 op Windows
6. [click2keyboard](https://github.com/thezenox/click2keyboard) en [trainer-cli, punt 2](https://github.com/cernyfr1/trainer-cli/issues/2)
7. [Makinolo over Zwift Play](https://www.makinolo.com/blog/2023/10/08/connecting-to-zwift-play-controllers/) en [over Zwift Ride](https://www.makinolo.com/blog/2024/07/26/zwift-ride-protocol/)
8. [Gebruiksvoorwaarden van Zwift](https://support.zwift.com/en_us/terms-of-service-HJt7VBYyH)
9. [Richtlijn 2009/24/EG](https://eur-lex.europa.eu/eli/dir/2009/24/oj), gelezen in de [kopie van legislation.gov.uk](https://www.legislation.gov.uk/eudr/2009/24/contents)
10. [OpenBikeControl](https://openbikecontrol.org/protocol)
11. [BikeControl, lijst met apparaten](https://github.com/OpenBikeControl/bikecontrol)
12. [Apparaten met OpenBikeControl](https://openbikecontrol.org/hardware)
13. [zwift-play-remote, beschrijving van het protocol](https://github.com/MarcelCode/zwift-play-remote/blob/main/docs/protocol.md). Geen licentie, dus geen code overnemen. De maker testte alleen de v2 op een apparaat
14. [zwiftclickpair](https://github.com/JustFabi/zwiftclickpair), MIT
15. [GearUp](https://github.com/OBellon/GearUp), MIT, gemeten aan een Click v2
16. [Gesprek bij zwiftplay, februari 2024](https://github.com/ajchellew/zwiftplay/pull/3), met de bytes van een echte eerste Click, en een eigenaar over de Play zonder versleuteling
17. [Zwift over de firmware van de Play](https://forums.zwift.com/t/zwift-play-firmware-release-notes/607977)
18. [zwift-play-shifter](https://github.com/bennyboijamin/zwift-play-shifter), op 31 december 2026 niet meer te openen
19. [fog-city, wijziging 683](https://github.com/BroderickHigby/fog-city/pull/683)
20. [Gesprek over vastlopend bijwerken van de Play](https://forums.zwift.com/t/zwift-play-firmware-update-hangs-september-2026/671127)
