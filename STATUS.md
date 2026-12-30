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

## Loopt nu

Stap 1: het eiland rond de camera, met verzonnen waardes.

## Wacht op de eigenaar

1. Het certificaat maken en `./install` draaien op de MacBook. Zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). Goed is: de laatste regel is `KLAAR: /Applications/RitEiland.app`. Dit kan wachten tot stap 1 klaarstaat om te testen.

## Nog niet getest op echte apparaten

- Ondertekenen met het eigen certificaat.
- Alles rond de echte uitsparing.
- Alles met de Kickr Core. Er is nog geen Bluetooth in de app.
