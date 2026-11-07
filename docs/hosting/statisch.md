# Hosting: statische host (voor statische sites)

Gedestilleerd uit eerdere projecten. Geschikt voor een statische host die uit een Git-branch bouwt en een
`_headers`-bestand ondersteunt. Headers-parser voor tests en dev-server: `templates/shared/headers.mjs`. Leg de
gekozen host en de instellingen vast in een ADR.

## Regels
- Alleen als er niets aan de serverkant afgedwongen hoeft te worden (rollen, beheer, geheime config). Anders de VPS-
  route. Alles in de build is publiek: ID's zijn adressen, geen sleutels.
- Gebruik geen serverless functies, formulieren, identity of analytics van de host: dan komt er geen data bij de
  host behalve CDN-logs.
- Bouw alleen de deploy-branches (`staging`, `production`); geen branch- of PR-previews; `main` deployt nooit.
- Release = fast-forward van de deploy-branch via `scripts/release-prepare.sh` (basis:
  `templates/vps/scripts/release-prepare.sh`; laat de `sudo …-release`-stap weg, de host bouwt zelf). Staging rolt
  de architect uit, productie alleen de opdrachtgever, met een getypt akkoord.
- Sla de build over als er niets aan de app veranderd is (vangnet); de padlijst is gelijk aan `APP_PATHS` van het
  releasescript, afgedwongen met een test.
- Eén omgevingsvariabele per site (`APP_ENV`); zonder die variabele faalt de build.
- De GitHub-koppeling van de host krijgt alleen toegang tot die ene repo. Automatische URL- en asset-optimalisatie
  uit; een extensieloze URL krijgt een eigen headerregel.
- `_headers`: CSP en `Cache-Control` **per documentpad**, niet op `/*` (hosts combineren alle matchende regels; twee
  CSP's gelden dan allebei). Elke `.html` een eigen regel, afgedwongen met een test. `no-store` op HTML en config;
  HSTS, `nosniff`, `Referrer-Policy: no-referrer`, `Permissions-Policy` op `/*`.
- `_headers` is de enige bron; de dev-server leest hetzelfde bestand (een overstap naar de VPS blijft klein).
- Elke app een eigen subdomein (eigen origin), via een CNAME naar de host.
- Optioneel: branchbescherming op `staging` en `production` in GitHub (geen force-push, geen delete).
