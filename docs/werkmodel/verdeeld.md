# Verdeeld werkmodel: architect in de cloud, agents lokaal

Gebruik dit model als een rol gereedschap of hardware nodig heeft dat alleen op een eigen machine staat (Xcode en de
simulator, een GPU, Blender, een aangesloten apparaat), terwijl de architect in de cloud draait (Claude Code op het
web, claude.ai/code). Gebaseerd op een project dat zo werkt. Het lokale model (alles in één sessie op de eigen
machine van de opdrachtgever) staat in `CLAUDE.md` §2.

## 1. Wie draait waar

| Rol | Draait | Communiceert via |
|---|---|---|
| Opdrachtgever | — | de architect (claude.ai/code), in de eigen taal |
| Architect | cloud | issues, issuecomments, docs-PR's, het QA-bord |
| Dispatcher | lokale machine (Mac of Linux), gebruiker `claude`, één Claude Code-sessie in de projectmap | issues en labels |
| Lokale agents (bijv. coder, 3D-artist) | lokale machine, gestart door de dispatcher | hun eigen issue en hun PR's |
| Cloud-agents (bijv. designer, researcher, CISO, marketing) | cloud, gestart door de architect | hun eigen issue, branch en PR |

Welke rol waar draait, staat in `CLAUDE.md` §2.

**GitHub is het enige kanaal.** Alles staat op schrift; niets hangt af van een live verbinding. Een slapende machine
vertraagt het werk alleen.

## 2. De lus
1. **De opdrachtgever vertelt de architect** wat er moet gebeuren.
2. **De architect legt het besluit vast** in een spec, ADR of de backlog, met een docs-PR die hij zelf merget.
3. **De architect schrijft een brief als issue** (§4). Eén issue is één taak. De backlog krijgt het issuenummer.
4. **Het werk start:**
   - lokale rol: de dispatcher pakt het issue op (`docs/werkmodel/dispatcher.md`);
   - cloudrol: de architect zet `status:taken` en start de agent zelf, met het issue als brief.

   De agent leest het issue **met alle comments** (`gh issue view <N> --comments`), en alleen bij de start (§7).
5. **De agent werkt:** een branch `<type>/<id>-<kort>`, een PR die naar het issue verwijst (`Refs #N`), en
   beelden (screenshots, stills, renders) in de repo. Hij merget zijn eigen PR als zijn checks groen zijn (§6).
6. **De agent rapporteert als comment op zijn eigen issue** (§5) en zet `status:done`, of `status:blocked` met de
   reden.
7. **De architect controleert:** hij leest het rapport en de PR, bekijkt de beelden, werkt de backlog (en het
   QA-bord) bij, sluit het issue en meldt het aan de opdrachtgever, kort en concreet en met de beelden.

## 3. Labels
`scripts/gh-labels.sh` maakt de vaste labels eenmalig aan (lokaal, met `gh`).

| Label | Betekenis | Gezet door |
|---|---|---|
| `agent:<rol>` | precies één per issue; `<rol>` is de naam van `.claude/agents/<rol>.md` | architect |
| `step:<mijlpaal>` | optioneel, bijv. `step:v0.3.0`; GitHub maakt een nieuw label zelf aan bij het issue | architect |
| `status:pause` | niet starten, of pauzeren als het al loopt; weghalen = starten of hervatten | architect |
| `status:taken` | opgepakt | dispatcher (lokaal) of architect (cloud) |
| `status:done` | klaar, rapport staat erin | agent |
| `status:blocked` | vastgelopen, reden staat in het rapport | agent |

In de backlog: `todo` = open issue, `bezig` = `status:taken`, `review` = `status:done` (architect controleert),
`klaar` = issue gesloten, `geblokkeerd` = `status:blocked`.

## 4. De brief (issuebody)
Dezelfde regels als in `CLAUDE.md` §4: verwijzingen in plaats van inhoud, het belangrijkste eerst.
```markdown
**Doel:** <één of twee zinnen>

**Lees eerst:** <bestanden en secties, in deze volgorde; nooit "lees docs/">

**Werk:**
1. …
2. …

**Acceptatie:**
- [ ] <toetsbaar criterium, met het testcommando>

**Beelden:** <welke screenshots/stills, waar in de repo>

**Branch:** `<type>/<id>-<kort>` · **Mergen:** <wie mag welke PR mergen; standaard: je eigen PR als je checks groen zijn>

**Rapporteren:** als comment op dit issue (format in `docs/werkmodel/verdeeld.md` §5), daarna `status:done` of
`status:blocked`.
```

## 5. Het rapport (comment van de agent op zijn eigen issue)
```markdown
**Gedaan:** …
**PR's en tag:** #…, `v…`
**Tests:** <aantallen; wat faalde, met de relevante uitvoer (alleen de fouten)>
**Beelden:** <paden of links>
**Open:** …
**Nodig van de opdrachtgever:** … (of: niets)
**Voor andere taken:** … (de architect zet dit door; zie §6)
```

## 6. Mergen en schrijfrechten
- **Elke agent merget zijn eigen PR** als zijn checks groen zijn (tests, lint, CI als die er is). Dit vervangt in dit
  model de regel "agents mergen nooit zelf" (`CLAUDE.md` §2).
- **Wordt een merge geweigerd,** dan stopt de agent en rapporteert. De architect beslist; daarna merget de agent
  op het woord van de architect, als comment in het issue.
- **De architect merget alleen docs-PR's** (specs, ADR's, backlog, zijn eigen docs). Hij schrijft geen productcode.
- **Een agent kan niet reageren op het issue van een andere agent** (het permissiesysteem weigerde dat). Notities
  voor een andere taak gaan in het eigen rapport; de architect zet ze door naar het andere issue.
- **QA-bord (optioneel):** `QA.md` op een orphan-branch `qa`, alleen door de architect geschreven, met
  `scripts/qa.sh open` en `scripts/qa.sh push`. Het script draait onder bash (de cloud heeft geen zsh) en zet zijn
  worktree in de clone (`.tmp/qa-board`), nooit erbuiten.

## 7. Late aanvullingen en voorrang
- **Een agent leest zijn issue alleen bij de start.** Een comment die later komt, bereikt een agent die al werkt
  niet. (In de praktijk: een crashrapport kwam als comment nadat de agent was begonnen; de agent zag het nooit en
  zette het issue op `status:blocked`.)
- **Informatie die later komt,** gaat daarom op een van twee manieren:
  - in een **nieuw issue**;
  - of in een comment, waarna de architect het issue **herstart**: hij haalt `status:taken` en `status:blocked`
    weg, zodat de dispatcher (of bij een cloudrol de architect zelf) een nieuwe agent start. Werkt de agent nog,
    zet dan eerst `status:pause` en wacht op zijn comment; haal daarna alle drie de labels weg.
- **Een agent die op een issue herstart, leest eerst alle comments** en gaat verder vanaf de bestaande branch.
- **Spoed voor laten gaan:** zet `status:pause` op het issue dat loopt. De dispatcher laat die agent stoppen (zoals
  bij pauzeren, §9) en start daarna het spoedissue. Haal de pauze weg als het spoedissue klaar is.
- **Logs en crashrapporten** van de opdrachtgever (bijv. van een testapparaat) komen als tekst in het issue, niet als
  bijlage of screenshot, zodat een agent ze kan lezen en doorzoeken.

## 8. Polling
**Architect (cloud):**
- **Zolang er een brief open is,** draait `scripts/watch-github.sh` op de achtergrond (Bash met
  `run_in_background`). Het controleert elke 5 minuten de issues en PR's die sinds het opgegeven tijdstip zijn
  gewijzigd, en stopt bij de eerste wijziging; de sessie wordt dan wakker. Het script print de regel
  `SINCE=<tijd>` voor de volgende ronde.
  - Een achtergrondcommando mag hoogstens 2 uur lopen; het script stopt zelf na 110 minuten. Start het opnieuw
    zolang er werk open is, en stop als er niets meer open is.
  - Eigen comments van de architect tellen ook als wijziging. Start daarna opnieuw met de nieuwe `SINCE`.
- **Vraagt de opdrachtgever "kijk over een half uur nog eens",** plan dan daarnaast een eenmalige check-in (een scheduled
  task), los van de lus.
- **Wat de lokale sessie doet,** kan de architect read-only zien door haar transcript te lezen (sessies en events
  opvragen). Berichten sturen kan niet (§11).

**Dispatcher (lokaal):** zet bij elke start een terugkerende controle van 5 minuten aan (Claude Code's `CronCreate`),
na eerst met `CronList` te kijken of die er al is, zodat hij nooit dubbel loopt. Zo'n controle verloopt na 7 dagen
of als de sessie stopt; herstart de dispatcher dus minstens wekelijks. Daarna haalt hij in wat bleef liggen (een
issue op `status:taken` zonder werkende agent, na slaap of een gesloten sessie). Zonder wijziging blijft hij stil.
Details: `docs/werkmodel/dispatcher.md`.

## 9. Pauzeren (de machine gaat slapen of uit)
- **De opdrachtgever meldt het aan de architect.** Die zet `status:pause` op de open issues van lokale rollen.
- **De dispatcher geeft de pauze door.** De agents committen hun WIP, pushen en controleren de remote, stoppen
  alleen hun eigen processen, en zetten in een comment waar ze zijn.
- **Hervatten** is het label weghalen.
- **Let op:** een test die liep toen de machine sliep, staat gewoon stil. Een run duurde ooit 12 uur wandtijd voor
  21 seconden werk. Lees een lange wandtijd niet als een hang zonder dat te controleren.

## 10. Regels in de cloud
- **`gh` is in de cloud alleen voor zoeken** (`gh api -X GET search/...`). Al het andere GitHub-werk (issues, PR's,
  labels, comments, merges) gaat via de GitHub-tools van de sessie.
- **Elke comment die de architect op GitHub plaatst, eindigt met de footer "Generated by Claude Code".**
- **Geen absolute paden in de repo.** Scripts vinden de repo vanaf hun eigen plek. De clone staat in de cloud en
  lokaal op een andere plek.
- **Secrets komen nooit in de repo, een issue of een log.** Deploysleutels, tokens en persoonsgegevens blijven op de
  lokale machine (`.secrets/`, `CLAUDE.md` §6).

## 11. Wat (nog) niet werkt
- **Berichten van de cloud naar een sessie op de lokale machine (Remote Control) worden geweigerd,** tenzij de opdrachtgever de
  cloudsessie als vertrouwd markeert. Dat is een eenmalige kaart op het apparaat van de opdrachtgever, en het beperkt
  die sessie voorgoed tot vertrouwde apparaten. Zonder die keuze blijven issues het kanaal; dat werkt ook goed. Het
  transcript lezen werkt wel.
- **Antwoorden van de lokale sessie naar de cloud** zijn niet getest.

## 12. De lokale machine inrichten (opdrachtgever, eenmalig)
1. **Een aparte gebruiker `claude`** (macOS: Systeeminstellingen › Gebruikers; Linux: `sudo adduser claude`), zonder
   beheerrechten en zonder `sudo`.
2. **Een fine-grained GitHub-token voor alleen deze repo**, voor `gh` onder die gebruiker
   (`gh auth login --with-token`). Rechten: Contents, Issues en Pull requests lezen en schrijven; Metadata lezen;
   Workflows alleen als agents CI-bestanden wijzigen.
3. **De repo clonen** in de home van `claude`, Claude Code installeren en inloggen.
4. **Toegang tot de hardware of het volume:**
   - macOS: draait een test bestanden van een volume (bijv. simulatortests), dan heeft de app waaruit de test start
     **Volledige schijftoegang** nodig. Start de test vanuit Terminal, dan is dat **Terminal**; de toegang van Xcode
     telt daar niet voor. Zonder die toegang faalt elke test die een bestand leest met "Operation not permitted".
     Herstart Terminal en de dispatcher na het toekennen.
   - Linux: zet `claude` alleen in de groepen die het apparaat nodig heeft (bijv. `video` voor een GPU, `dialout`
     of `plugdev` voor USB-apparaten), niet in `docker` of `sudo`.
5. **De labels aanmaken:** `scripts/gh-labels.sh <lokale rollen> <cloudrollen>`, als `claude`.
6. **De dispatcher starten** in de projectmap, als `claude`:
   `claude "Je bent de dispatcher. Lees docs/werkmodel/dispatcher.md en begin."`
7. **De architect starten** op claude.ai/code, met deze repo als bron.
