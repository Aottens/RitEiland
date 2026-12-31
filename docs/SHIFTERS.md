# Knoppen op het stuur, zonder Zwift

Uitgezocht op 31 december 2026. Alleen gelezen, niets geprobeerd en niets gebouwd.

## Conclusie

- **Een Zwift Click werkt technisch zonder Zwift**, volgens makers van andere apps. De eerste versie is het eenvoudigst. Bij de tweede versie zit er een slot op de linker knop.
- **De voorwaarden van Zwift verbieden het** om de beveiliging of firmware van een verbonden apparaat na te bouwen of te omzeilen, ook voor gebruik met een andere app. Dat is het grootste bezwaar.
- **Koop er geen voor RitEiland.** Schakelen kan al met de knoppen in het eiland en met de sneltoetsen.
- **Wil je toch iets op het stuur:** een los Bluetooth-toetsenbordje dat zelf Control + Option + pijl omhoog en omlaag kan sturen. Daar hoeft niets voor gebouwd te worden. Dit is nog niet geprobeerd.

## Welke Click is het?

| | Eerste versie | Click v2 |
|---|---|---|
| Uiterlijk | 1 blokje met + en − | 2 blokjes met elk 5 knoppen |
| Ontgrendelen via Zwift | Niet nodig [1] | Rechts niet. Links: de bronnen spreken elkaar tegen |
| Versleuteling van de knoppen | Nee [1] | Nee [2][3] |
| Oordeel | Kan waarschijnlijk | Alleen rechts kan waarschijnlijk |

Rechts op de v2 zitten 5 knoppen, waaronder + en B. BikeControl gebruikt + voor zwaarder en B voor lichter [4]. Eén kant is dus genoeg.

## Hoe het bericht eruitziet

Uit openbare beschrijvingen van anderen, niet van Zwift zelf:

- De knop is te vinden via Bluetooth. De v2 zendt dienst `FC82` uit [2][3]. Een andere bron noemt voor de v2 de lange dienst `00000001-19ca-4651-86e5-fa29dcdd09d1` [5]. Dat kan aan de firmware liggen.
- De app schrijft eerst de tekst `RideOn`. De knop antwoordt daar ook mee [3]. Twee projecten sturen er nog extra bytes achteraan [5][6].
- Daarna komt er een bericht per druk. Bij de eerste versie begint dat met `0x37`, bij de v2 met `0x23` [6]. Bij de v2 is elke knop één bit, en een 0 betekent ingedrukt [2][3].
- Drie projecten sturen elke 3 seconden opnieuw `RideOn` [2][5][6]. Volgens één daarvan valt de knop anders na ongeveer een minuut in slaap [6]. Een vierde had dat in een test van 105 seconden niet nodig [3].
- De knop praat met één app tegelijk. Zwift en Zwift Companion moeten dus dicht zijn [2].

De oudere Zwift Play gebruikte wel versleuteling [7].

## Het slot op de linker knop van de v2

De bronnen zijn het niet eens:

- Volgens zwiftboard werkt links alleen na een tijdelijke ontgrendeling door de servers van Zwift, met je Zwift-account [5].
- Volgens BikeControl duurt die ontgrendeling ongeveer 24 uur. Zonder ontgrendeling herstart die app de linker knop ongeveer elke minuut, en gaan er 1 tot 2 seconden drukken verloren [4].
- Volgens click-bridge vraagt links wel om een antwoord, maar bleef hij in hun test op macOS ook zonder antwoord werken [2].

BikeControl waarschuwt dat nieuwe firmware dit kan veranderen [4].

## Wat mag

Dit is geen juridisch advies.

- **Voorwaarden van Zwift**, bijgewerkt op 3 december 2026, artikel 5, punt viii en ix [8]. Verboden zijn het ontleden, wijzigen en omzeilen van de beveiliging, firmware en software van apparaten die met Zwift verbonden zijn, ook om ze met een andere app te laten werken. Zwift mag je account dan sluiten. Of dit ook geldt als je nooit een account had, heb ik niet kunnen vaststellen.
- **Europese richtlijn 2009/24/EG** [9]. Je mag bestuderen hoe een programma werkt dat je mag gebruiken, en een contract kan dat niet verbieden. Dat is geen vrijbrief om een slot te omzeilen.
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

- **Bluetooth-toetsenbordje.** Voor macOS is dat een gewoon toetsenbord. Kan het Control + Option + pijl sturen, dan zou het met de bestaande sneltoetsen moeten werken. Let op: veel goedkope afstandsbedieningen sturen alleen volume of afspelen. Die werken niet.
- **OpenBikeControl.** Een open protocol, gemaakt om door andere apps gebruikt te worden, met vaste berichten voor zwaarder en lichter [10]. Juridisch de beste keuze. De site noemt maar één apparaat dat het zelf spreekt: de Stages SB200, een hele fiets.
- **Shimano Di2, SRAM AXS, CYCPLUS BC2 en andere.** BikeControl ondersteunt ze [11]. Een openbare beschrijving door de makers heb ik niet gevonden. Niet verder uitgezocht.

## Advies

1. Rijd eerst met de sneltoetsen en de knoppen in het eiland. Mis je niets, dan is dit klaar.
2. Heb je al een Click, vertel dan welke. Beslis daarna of je het bezwaar van de voorwaarden aanvaardt.
   - Eerste versie: een kleine proef is zinvol.
   - v2: alleen de rechter knop, zonder ontgrendelen.
3. Heb je er geen, koop er dan geen. Probeer eerder een Bluetooth-toetsenbordje.

Bouwen begint pas na jouw keuze.

## Niet zeker

- Bijna alles over de Click komt van makers van andere apps, niet van Zwift.
- Voor de eerste versie is er één duidelijke bron: BikeControl. Een beschreven test op een Mac heb ik daarvoor niet gevonden.
- Of de rechter knop van de v2 echt zonder de linker kan. BikeControl zegt van wel [4]. Volgens zwiftboard houdt een verbinding met links de rechter knop wakker [5].
- Niemand schrijft op hoe stabiel de verbinding is tijdens een rit van een uur.
- Niets hiervan is met RitEiland geprobeerd.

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
9. Richtlijn 2009/24/EG, [artikel 5](https://www.legislation.gov.uk/eudr/2009/24/article/5), [6](https://www.legislation.gov.uk/eudr/2009/24/article/6) en [8](https://www.legislation.gov.uk/eudr/2009/24/article/8)
10. [OpenBikeControl](https://openbikecontrol.org/protocol)
11. [BikeControl, lijst met apparaten](https://github.com/OpenBikeControl/bikecontrol)
