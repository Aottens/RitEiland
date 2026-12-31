# Installeren op de MacBook

Nodig: macOS 27 op Apple Silicon. Geen Xcode, geen Terminal en geen certificaat.

## Installeren of bijwerken

1. Download [RitEiland.pkg](https://github.com/Aottens/RitEiland/releases/latest/download/RitEiland.pkg). Deze link geeft altijd de nieuwste versie.
2. Open het bestand. macOS houdt het tegen, omdat Apple de maker niet kent. Klik op **Gereed**, niet op de prullenmand.
3. Open **Systeeminstellingen > Privacy en beveiliging**, scrol naar **Beveiliging** en klik bij RitEiland.pkg op **Open toch**. Vul je Mac-wachtwoord in.
4. Klik in het installatieprogramma steeds op **Ga door** en daarna op **Installeer**. Is RitEiland nog open, dan vraagt het om de app te sluiten. Doe dat niet tijdens een rit.

Goed is: RitEiland staat in de map Apps en opent zonder waarschuwing.

Stap 2 en 3 zijn bij elke nieuwe versie nodig. Ze vallen alleen weg met een betaald ontwikkelaarsaccount van Apple.

Oudere versies staan bij de [releases](https://github.com/Aottens/RitEiland/releases). Je kunt ze op dezelfde manier terugzetten. Je trainingen, ritten en instellingen blijven staan.

## Hoe een versie ontstaat

Na een merge naar `main` draait GitHub eerst `./check`. Slaagt die, dan maakt GitHub het pakket en zet het in een release. Het laatste getal van de versie is het nummer van die run. Volgen merges elkaar snel op, dan kan er een versie worden overgeslagen. De nieuwste bevat dan alles.

Het pakket is niet met een certificaat ondertekend. De app krijgt wel een vaste identiteit: `io.github.aottens.riteiland`. Zo hoort macOS de toestemming voor Bluetooth te onthouden na een nieuwe versie. Het nadeel: een andere app op je Mac die zich zo noemt, kan die toestemming ook gebruiken.

## Nog niet getest

Het pakket is gebouwd en weer uitgepakt, en de app erin klopt. Nog niet getest: het installeren zelf, de waarschuwing van macOS en of de toestemming voor Bluetooth na een nieuwe versie blijft.

## Anders: zelf bouwen met `./install`

Dit hoeft niet als je het pakket gebruikt. Kies één van de twee: door te wisselen vraagt macOS waarschijnlijk opnieuw om Bluetooth. Gebruikte je eerst het pakket, gooi dan eerst de app uit de map Apps weg. Je maakt één keer een certificaat. Daarna is `./install` genoeg. Ook dit is nog niet op de MacBook getest.

### Nodig

- macOS 27 op Apple Silicon.
- Xcode 27.

### Eenmalig: het certificaat maken

Doe dit op de MacBook.

1. Druk op Command + spatie, typ `Sleutelhangertoegang` en druk op Enter. Zie je een venster over de app Wachtwoorden? Klik op **Open Sleutelhangertoegang**.
2. Kies in de menubalk: **Sleutelhangertoegang > Certificaatassistent > Maak een certificaat aan…**
3. Vul in:
   - Naam: `RitEiland` (precies zo, met hoofdletter R en E)
   - Identiteitstype: **Zelfondertekende root**
   - Certificaattype: **Codeondertekening**
4. Vink **Laat mij standaardinstellingen negeren** aan. Klik op **Ga door**.
5. Zet de geldigheid op `3650` dagen (10 jaar). Standaard is het 365 dagen, en dan moet je volgend jaar opnieuw beginnen.
6. Klik steeds op **Ga door** en verander niets. Je hoeft geen naam, e-mailadres of andere gegevens in te vullen.
7. Klik op **Maak aan** en daarna op **Gereed**.

Controleer het in Terminal:

```bash
security find-identity -p codesigning
```

Goed is: er staat een regel met `"RitEiland"`. Staat er `CSSMERR_TP_NOT_TRUSTED` achter, dan is dat geen probleem.

### Installeren of bijwerken

De eerste keer:

```bash
git clone https://github.com/Aottens/RitEiland.git ~/dev/RitEiland
```

Daarna elke keer:

```bash
cd ~/dev/RitEiland && git pull && ./install
```

Vraagt macOS of `codesign` je sleutel mag gebruiken? Vul je Mac-wachtwoord in en klik op **Sta altijd toe**.

Goed is: de laatste regel is `KLAAR: /Applications/RitEiland.app`.

### Waarom een vast certificaat

macOS onthoudt de toestemming voor Bluetooth per app en per ondertekening. Met steeds hetzelfde certificaat blijft de app voor macOS dezelfde app. Een nieuw certificaat betekent waarschijnlijk opnieuw toestemming geven.

- Bewaar het certificaat. Verwijder het niet uit Sleutelhangertoegang.
- Het certificaat en de sleutel blijven op je MacBook. Zet ze nooit in deze repo.
- Het certificaat is alleen voor je eigen Macs. Andere mensen kunnen de app zo niet zonder waarschuwing openen.
