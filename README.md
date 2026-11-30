# project-template

Startpakket voor een nieuw softwareproject met Claude Code: een Claude-architect en de agents coder, designer,
CISO en researcher. Gebaseerd op de werkwijze van een aantal echte projecten (2026). Hosting-standaard: een VPS voor
alles wat geen statische site is, beheerd door een **VPS-Host-manager** (een eigen platformproject dat proxy, compose
en release verzorgt; een app levert alleen broncode, `deploy/Dockerfile` en `deploy/app.json`), en een statische host
voor statische sites. Jij bent in deze
template de **opdrachtgever**: je bepaalt wat er gebouwd wordt, keurt specs en ADR's goed en geeft akkoord op
productie.

## Gebruik
Je hebt [Claude Code](https://claude.com/claude-code), git en (voor GitHub) `gh` nodig.
```sh
<template-map>/new-project.sh ~/Projecten/<NieuwProject>
cd ~/Projecten/<NieuwProject>
claude
```
Typ bijvoorbeeld "start". De architect ziet de status **NIEUW** in `CLAUDE.md` en:
1. stelt de intakevragen (doel, gebruikers, fasen, stack, hosting, privacy, design, logins, GitHub, werkmodel, taal);
2. richt alles in één keer in: git, GitHub (private), docs, de eerste spec en ADR's, de backlog en de agents;
3. legt jou spec 001, het stackvoorstel en de benodigde logins voor;
4. haalt het bootstrapblok weg en werkt daarna volgens de vaste werkwijze.

### Werkmodel
- **Lokaal** (standaard): de architect en alle agents draaien in één sessie op je eigen machine.
- **Verdeeld**: de architect (en bijv. marketing of research) draait in de cloud op claude.ai/code, en agents die
  lokale tools of hardware nodig hebben (Xcode en simulator, GPU, een apparaat) draaien op een Mac of Linux-machine.
  Een lokale dispatcher-sessie start ze. GitHub-issues zijn het enige kanaal: brief = issue, rapport = comment,
  status = labels. Een slapende machine vertraagt het werk alleen. Zie `docs/werkmodel/verdeeld.md`.

## Inhoud
| Bestand | Wordt in het project |
|---|---|
| `CLAUDE.md.template` | `CLAUDE.md`: rollen, agentbeleid, werkwijze, contextbeheer, secrets-regels, hosting, lessen |
| `.claude/agents/*.md` | de definities van de agents coder, designer, CISO en researcher |
| `docs/specs/_template.md`, `docs/adr/0000-template.md`, `docs/handoffs/_template.md` | sjablonen |
| `docs/BACKLOG.md.template` | `docs/BACKLOG.md` |
| `docs/hosting/vps-docker.md`, `docs/hosting/statisch.md` | de twee hostingroutes voor een app; de architect houdt er één |
| `docs/hosting/host-manager.md`, `docs/hosting/app-contract.md` | alleen voor een platformproject: een eigen VPS-Host-manager opzetten, en het generieke app-contract |
| `docs/handoffs/_rfc-hosting.md`, `docs/ops/_draaiboek.md` | sjablonen voor een hosting-RFC (deel 1 en 2) en een draaiboek |
| `docs/patronen/accounts.md` | het patroon voor accounts en beheer (passkeys, eerste beheersaccount via een job, step-up); alleen bij logins |
| `templates/vps/`, `templates/shared/` | herbruikbare sjablonen (release-prepare, headers-parser) |
| `docs/werkmodel/verdeeld.md`, `docs/werkmodel/dispatcher.md` | het verdeelde werkmodel en de instructie voor de lokale dispatcher (alleen bij verdeeld) |
| `templates/verdeeld/scripts/` | `watch-github.sh` (polling door de architect), `gh-labels.sh` (labels), `qa.sh` (QA-bord) |
| `gitignore.template` | `.gitignore` (secrets, data, back-ups, logs, worktrees) |
| `new-project.sh` | het script dat het bovenstaande kopieert, met `.secrets/` als chmod 700 |

## Aanpassen aan jezelf
- De standaarden in de intake (`CLAUDE.md.template` §0.1: stack, inlog, hosting, taal) zijn een uitgangspunt. Pas
  ze aan naar je eigen voorkeuren; de architect vraagt per project wat afwijkt.
- De hostingroutes noemen geen provider. Kies die per project en leg hem vast in een ADR.
- De VPS-route gaat uit van een VPS-Host-manager. `<hm>-release` en de andere commando's in
  `docs/hosting/vps-docker.md` zijn plaatshouders: vervang ze door de namen uit het app-contract van je eigen
  VPS-Host-manager. **Heb je er nog geen?** Start dan eerst een project met deze template en kies in de intake
  "platformproject": de architect zet de VPS-Host-manager op volgens `docs/hosting/host-manager.md` en
  `docs/hosting/app-contract.md`. Daarna maak je de apps.

## Onderhoud
Leer je in een project iets nieuws (een regel, een valkuil, een betere werkwijze)? Zet het dan in
`CLAUDE.md.template` §8 (lessen) of in de juiste sectie, en neem het op in je eigen kopie van deze template.
