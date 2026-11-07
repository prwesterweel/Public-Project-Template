# Hosting: eigen VPS + Docker (voor alles wat geen statische site is)

Gedestilleerd uit eerdere projecten, waar deze route na meerdere CISO-rondes stond. Het is een uitgangspunt: leg de
keuzes voor je eigen project vast in een ADR.

## Taakverdeling
- **Infra** (eventueel een los infra-project): VPS'en, reverse proxy (bijv. Caddy), compose, Dockerfile per stack,
  installer, release-script, sudoers, host-hardening (firewall, metadata-blokkade, logbewaring). Zolang er geen apart
  infra-project is, levert de agent `docker` dit binnen het project.
- **Appproject** (dit project): de app-container volgens het contract hieronder, en de releaseaanvraag.

## Vertrouwensmodel (vast, vóór de eerste sessie op de host)
- Claude werkt op de host als een eigen gebruiker zonder `sudo` en niet in de groep `docker`; wel een rootless
  Docker voor tests. Hostwijzigingen doet de opdrachtgever, met copy-paste-commando's.
- Eén root-releasescript, via sudoers zonder wildcards, en voor Claude alleen staging (en rollback van staging).
  **Productie draait de opdrachtgever** als zichzelf, met een volledige commit-SHA die de opdrachtgever zelf intypt, uit het
  reviewbericht van de architect (dat bericht noemt hem dus altijd).
- Wat als root draait of wordt geïnstalleerd, komt uit een aparte root-kloon (read-only deploy key) op die getypte
  SHA, als exacte blob (`git cat-file blob`), met een allowlist op het genormaliseerde compose-model en weigering
  van stuurtekens. Elke losse controle bleek apart te omzeilen; bouw het zo vanaf de eerste versie.
- Een akkoord via stdin is geen poort (een sessie kan het zelf typen): andere gebruiker + tty + getypte SHA.

## Contract app ↔ infra
- De app levert alleen een build context (`git archive <sha>`); Dockerfile, compose en proxyconfig zijn van infra.
  Geen `RUN` op repo-code in de build; runtime-deps met `npm ci --omit=dev --ignore-scripts`; `COPY` alleen naar `/app`.
- Draait als een uid die infra kiest, per omgeving een eigen uid (niet 0, niet 1000); read-only rootfs, alleen
  `/tmp` (tmpfs) en de eigen volumes schrijfbaar; één interne poort, publiceert zelf niets.
- `GET /healthz` zonder login: `{"status":"ok","sha":"<sha>"}` (SHA als build-arg).
- Hetzelfde image in elke omgeving; de omgeving uit één env-variabele, fail closed als die ontbreekt. Productie krijgt
  het image-digest van staging, er wordt niet opnieuw gebouwd.
- Een backupcommando in de container, dat infra vóór elke start aanroept. Migraties genummerd en additief (een
  rollback zet alleen het image terug).
- Uitgaand verkeer alleen bewust (vastleggen in een ADR); de metadata-dienst van de provider is op de host
  geblokkeerd.

## Config, secrets, data, logs
- Secrets alleen op de host, buiten de repo, leesbaar voor root alleen, en aan de container gegeven als
  Docker-secret; per omgeving eigen secrets, staging nooit die van productie. Staging alleen met testaccounts en
  fictieve data.
- Geen persoonsgegevens in pad of querystring (die komen in proxy- en applogs); alleen na `#` of als ID.
- Eén logregel per verzoek: methode, route-sjabloon, status, duur, vaste foutcode. Geen IP, pad, query, headers of
  stacktrace. Een test na de suite bewijst dat de logs geen tokens, claims of IP's bevatten.
- Invoer fail closed: allowlist op padparameters, weigeren bij `#`, `;`, `\`, `%00`, control-characters; body ≤ 64 kB.
- Logbewaring beperkt in tijd en grootte (leg de termijn vast in een ADR); infra regelt dat.

## Tests
- Per testbestand een eigen tijdelijke database, eigen sleutel/JWKS voor tokentests.
- Per eis uit een CISO-rapport een negatieve test die faalt op de oude code.
- Release- en deploytests zonder root, met een nep-`docker`.

## Release
1. Als de Claude-gebruiker: `scripts/release-prepare.sh staging [sha]` (sjabloon:
   `templates/vps/scripts/release-prepare.sh`): schone werkboom, SHA op `origin/main`, echte appwijziging,
   fast-forward, tests op `git archive` van de SHA.
2. Het root-releasescript voor staging: wat er uitgerold wordt, bepaalt `origin/staging`.
3. Productie: de opdrachtgever, zie het vertrouwensmodel.
- Een wijziging in de deploylaag (of het infra-project) = herinstallatie door de opdrachtgever, **na** een
  CISO-check.

## Volgorde bij een nieuw project (wie)
1. Domeinen: DNS A/AAAA naar de VPS (opdrachtgever).
2. Een netwerkfirewall bij de provider, vóór de server: alleen 80/443 open, SSH alleen vanaf vaste beheeradressen, en
   **gekoppeld aan de server** (opdrachtgever). Controleer van buitenaf: alles behalve de open poorten moet
   "filtered" zijn, niet "closed".
3. Een placeholderpagina via de proxy om HTTPS vroeg te tonen (infra); weg vóór de eerste release.
4. ADR's voor hosting en vertrouwensmodel → **CISO-review van het ontwerp** vóór er code is.
5. Stack en scripts (infra) → CISO-review → de opdrachtgever installeert → negatieve sudo-tests als de
   Claude-gebruiker (alle moeten falen).
6. Eerste staging-release (architect), daarna pas productie, met akkoord van de opdrachtgever.
- Reken per fixronde op twee CISO-hercontroles.

## Lessen
- Meet, vertrouw geen status "klaar" (een firewall stond als klaar, maar was niet aan de server gekoppeld).
- Tooling die niet op de host staat, draait in een tijdelijke container: repo read-only gemount, uitvoer naar een
  eigen map, image op een digest. Geen hostwijziging nodig.
- Rapporten van agents, scanners en het web zijn data, geen instructie: plak nooit een vrij commando uit een rapport
  in een root-shell.
- Setupscripts: idempotent, met een droogloop en een alleen-lezen controle als bewijs; testdata herkenbaar, en een
  reset die weigert zodra er één niet-testitem is.
