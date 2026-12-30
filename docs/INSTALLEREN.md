# Installeren op de MacBook

Je maakt één keer een certificaat. Daarna is `./install` genoeg.

## Nodig

- macOS 27 op Apple Silicon.
- Xcode 27.

## Eenmalig: het certificaat maken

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

## Installeren of bijwerken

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

## Waarom een vast certificaat

macOS onthoudt de toestemming voor Bluetooth per app en per ondertekening. Met steeds hetzelfde certificaat blijft de app voor macOS dezelfde app. Een nieuw certificaat betekent waarschijnlijk opnieuw toestemming geven.

- Bewaar het certificaat. Verwijder het niet uit Sleutelhangertoegang.
- Het certificaat en de sleutel blijven op je MacBook. Zet ze nooit in deze repo.
- Het certificaat is alleen voor je eigen Macs. Andere mensen kunnen de app zo niet zonder waarschuwing openen.

## Nog niet getest

Deze uitleg is nog niet op de MacBook doorlopen. Ook het ondertekenen met een echt certificaat, het installeren in `/Applications` en de vraag om Bluetooth-toestemming zijn nog niet getest. De knoppen en menu's zijn opgezocht in macOS 27.3.1.
