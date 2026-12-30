# RitEiland

Doel: een Mac-app voor binnen fietsen, die een Wahoo Kickr Core aanstuurt in erg-modus en de waardes toont in een zwart eiland rond de camera-uitsparing, boven een schermvullende video. Wat daarvan al bestaat, staat in STATUS.md.

Lees eerst [STATUS.md](STATUS.md) voor de stand en [docs/PITCH.md](docs/PITCH.md) voor het plan.

## Opdrachten

| Opdracht | Wat |
|---|---|
| `./check` | Bouwt en test alles. 0 is goed, al het andere is fout. |
| `swift run eiland-png [--straks] [--pauze] [--open] [bestand.png]` | Slaat het eiland met nep-uitsparing op. Standaard: `uitvoer/eiland.png`. |
| `./install --proef` | Bouwt de app en controleert de bundel. Installeert niets. |
| `./install` | Bouwt, ondertekent en installeert. Alleen op de MacBook. Zie [docs/INSTALLEREN.md](docs/INSTALLEREN.md). |

## Opbouw

- `Sources/RitEilandKern`: de regels van de app. Alleen Foundation, geen vensters en geen Bluetooth. Hier zitten ook het inlezen van .zwo, de trainingsklok (`Rit`), de versnelde klok en de nagebootste trainer.
- `Sources/EilandBeeld`: het uiterlijk van het eiland, zonder venster.
- `Sources/EilandVenster`: het zwevende venster om het eiland heen. Pakt nooit de focus.
- `Sources/RitEiland`: de app zelf, met het hoofdvenster. Zo dun mogelijk. `Rijder` verbindt de vensters met een rit.
- `trainingen/`: 10 .zwo-bestanden. Niet aanpassen.

## Zo werk je

1. Elke stap uit `docs/PITCH.md` krijgt een eigen sessie. Zo blijft de context klein. Begin de volgende stap dus niet in dezelfde sessie.
2. Eén onderwerp per branch en per PR.
3. `./check` slaagt voordat je pusht.
4. Laat een aparte agent de wijziging nakijken en los de fouten op.
5. Zet daarna auto-merge aan. `main` heeft een ruleset die de check verplicht. Omzeil die nooit.
6. Werk `STATUS.md` bij in dezelfde PR als er iets klaar is of op de eigenaar wacht. Zet er ook in wat de volgende sessie moet weten.

## Regels

- Deze repo is openbaar. Nooit persoonlijke gegevens, sleutels, certificaten of de privéversie van de pitch erin. Dat geldt ook voor commits en PR-teksten. Gebruik het noreply-adres van GitHub.
- Zeg nooit dat iets op de Kickr of rond de echte uitsparing werkt voordat de eigenaar het heeft getest. Wel goed: "nagebootst getest".
- Stuur nooit een doel buiten de ingestelde grenzen. Die beginnen op 40 tot 600 W en gaan nooit onder 40 of boven 1000 W. Gebruik altijd `Doelvermogen`.
- De maat van de echte uitsparing komt van macOS, nooit uit de code.
- Tijd komt uit een klok, nooit uit het tellen van tikken.
- Geen `.xcodeproj`. Geen externe pakketten.
- Nooit een self-hosted runner: iedereen kan een PR openen.
- Werk je Xcode bij, pas dan ook `.github/workflows/check.yml` aan.
- Code van Jonna (MIT) mag met de licentietekst erbij. Code van Auuki (AGPL) nooit.
- Namen in de code en teksten zijn Nederlands.

## Eerst vragen

Iets installeren, iets nieuws openbaar maken dat niet bij de opdracht hoort (zoals privégegevens, een release of een pagina), een externe dienst koppelen, kosten maken, instellingen van de repo wijzigen of de eerste versie uitbreiden.

## Schrijven aan de eigenaar

- Conclusie eerst, korte zinnen, concrete waardes, weinig vragen tegelijk.
- Eén testverzoek tegelijk, met genummerde stappen en wat er goed is.
