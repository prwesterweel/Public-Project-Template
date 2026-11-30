# Het app-contract: wat een app levert aan de VPS-Host-manager

Generiek sjabloon. Een platformproject (`docs/hosting/host-manager.md`) neemt dit over als zijn eigen spec "app-contract",
vult de grenzen in en houdt die spec als de geldende versie. Een app-project (`docs/hosting/vps-docker.md`) leest de
spec van zijn eigen VPS-Host-manager; dit bestand is dan alleen achtergrond.

In dit bestand: `<hm>-release`, `<hm>-install` en `<hm>-status` zijn de root-scripts van het platform, `<app>` is de
naam van de app, en "de opdrachtgever" is degene die root-stappen op de host uitvoert.

## 1. Wat de app levert (in de eigen repo, op een sha)
1. **Een `Dockerfile`** (standaard `deploy/Dockerfile`; het pad staat in het manifest). `<hm>-release` controleert bij
   de build:
   - een basis-image op digest (`FROM image:tag@sha256:…`);
   - `USER` met een numerieke uid ≠ 0, uit het manifest;
   - geen secrets in het image en geen `ADD` van een URL;
   - een maximale image-grootte (bijv. 500 MB, per app af te spreken).
2. **Het manifest `deploy/app.json`** (§2).
3. **Optioneel jobs in hetzelfde image** (`backup`, `migrate`, `restore`, eigen jobs): een eenmalige container zonder
   netwerk, tenzij de job uitdrukkelijk egress krijgt (§2, "Jobs").
4. **Een health-endpoint** (bijv. `/healthz`): 200 als de app werkt, zonder login en zonder inhoud uit de data. Liefst
   `{"status":"ok","sha":"<sha>"}`, met de sha als build-arg.
5. **`deploy/` alleen in ASCII.** Een niet-ASCII-teken in een commentaar kan een goedkeuring tegenhouden; leg het vast
   met een test.

## 2. Het manifest `deploy/app.json`
Het schema is **gesloten**: een onbekende sleutel, een verkeerd type of een waarde buiten de grenzen is een harde fout.
Elke vrije tekst heeft een maximumlengte (bijv. 500 tekens). Zet alle grenzen in de spec vóór de eerste app.

```json
{
  "schema": 1,
  "app": "<app>",
  "dockerfile": "deploy/Dockerfile",
  "environments": {
    "staging":    { "branch": "staging",    "hostnames": ["<app>-staging.<domein>"], "uid": "<uid van het platform>" },
    "production": { "branch": "production", "hostnames": ["<app>.<domein>"],         "uid": "<uid van het platform>" }
  },
  "build_args": { "APP_SHA": "{sha}" },
  "port": 8080,
  "health": { "path": "/healthz", "expect_sha": true },
  "mem_limit": "256m",
  "pids_limit": 64,
  "cpus": 0.5,
  "volumes": { "data": "/data", "backup": "/backup" },
  "env": {
    "fixed": { "NODE_ENV": "production", "DATA_DIR": "/data" },
    "allowed": ["APP_SESSION_KEY"]
  },
  "egress": false,
  "egress_reason": null,
  "jobs": {
    "backup": ["node", "src/jobs/backup.js"],
    "migrate": null,
    "restore": null,
    "accounts": { "command": ["node", "src/jobs/accounts.js"], "who": "owner", "stdout": "terminal-only" }
  },
  "timers": [ { "job": "backup", "calendar": "daily 03:15" } ],
  "first_release": { "mode": "stop-when-empty", "data_marker": "app.sqlite" },
  "container": { "tmpfs_tmp": "16m", "stop_grace_period": "20s", "tz": "Europe/Amsterdam" },
  "backup": { "export_dir": "/srv/<app>-backups", "cert": "/run/backup-cert.pem" },
  "proxy": {
    "max_body": "8KB",
    "max_body_paths": { "/api/*": "64KB" },
    "access_log": false,
    "headers": "app",
    "buffer_body": false,
    "strip_client_ip": true,
    "client_ip": null,
    "trusted_proxy_env": null
  }
}
```

### Velden
- **`environments`:** `main` alleen, of `staging` + `production`. Per omgeving: `branch`, `hostnames`, `uid` (uitgedeeld
  door het platform, nooit 0 of 1000), en eventueel `env` met extra vaste waarden. De uid krijgt de volumes van die
  omgeving; het platform doet de `chown` en controleert die, ook voor de job-container.
- **`build_args`:** vaste build-args. `{sha}` vervangt het platform door de sha die wordt uitgerold.
- **`health`:** `path` geeft 200 als de app werkt. Met `expect_sha: true` moet het antwoord JSON zijn met `"sha"` gelijk
  aan de uitgerolde sha; anders volgt een rollback.
- **`mem_limit`, `pids_limit`, `cpus`:** verplichte limieten (`cpus` optioneel, met grenzen, bijv. 0.1–2.0). Het platform
  zet ze op de app en op elke job-container.
- **`env.allowed`:** de enige sleutels die in `/etc/<app>/app.env` mogen staan, geheim of niet. Het platform weigert een
  andere sleutel, en een waarde met `$`, een aanhalingsteken, een backslash of een control character. `env.fixed` wint
  altijd van `app.env`.
- **`egress`:** `false`, of `true` met een `egress_reason` (verplicht; de CISO van het platform toetst de reden). Elke
  omgeving krijgt dan een eigen egress-netwerk; nooit één netwerk voor staging en productie, want dan bereikt staging
  productie buiten de proxy om.
- **Jobs:**
  - een job krijgt **geen argumenten**: `<hm>-release <app> job <naam> [staging|production]` draait precies het
    commando uit het manifest. Een variant is een eigen job;
  - `migrate: null` betekent dat de app zelf migreert bij de start; dan is `backup` verplicht en draait die vóór de
    start;
  - **jobs van de opdrachtgever** (`"who": "owner"`, `"stdout": "terminal-only"`): alleen de opdrachtgever, alleen op
    een terminal, nooit een timer of de AI-gebruiker. Stdout gaat alleen naar het scherm en wordt nergens bewaard.
    Stdin is de terminal, als **pipe, geen TTY**: controleer niet op `isTTY`, maar stop netjes bij een lege of gesloten
    stdin (`ERROR no_input`). Zo'n job draait ook op het image van een lege eerste release, zodat de opdrachtgever de
    data kan voorbereiden;
  - **jobs met egress** (`{"command": [...], "egress": true}`): alleen in een app met `egress: true`, op het
    egress-netwerk van de eigen omgeving, alleen het volume `data`, en een vaste maximale looptijd (bijv. 1 uur).
    `backup`, `migrate` en `restore` hebben nooit egress, en een job van de opdrachtgever ook niet;
  - **`restore`:** alleen de opdrachtgever, op een terminal. Het ontsleutelde archief komt uit een vaste uploadmap, wordt
    alleen-lezen gemount en daarna gewist.
- **Uitvoer van jobs is onvertrouwd.** Het outputfilter laat een regel (stdout en stderr samen) alleen door als hij
  **in zijn geheel** past op één vorm, met alleen tekens uit `[a-z0-9_.-]`: `OK <woord>`, `COUNT <naam>=<getal>`,
  `SCHEMA <getal>`, `ERROR <code>`, `WARN cert-expires <datum>`. De rest ziet alleen de opdrachtgever, root-only.
- **`timers`:** leesbare tijden (`"daily 03:15"`, `"weekly Tue 05:30"`), in de tijdzone van de host; optioneel
  `"environments": ["staging"]`. Het platform maakt er systemd-timers van. Een omgeving zonder release wordt
  overgeslagen met een melding.
- **`first_release`:** `start`, of `stop-when-empty` met een `data_marker`. Een lege eerste release bouwt het image maar
  start de app niet; de opdrachtgever maakt de data aan met een job, en de volgende release start de app. Laat de app
  ook zelf weigeren zonder markering.
- **`backup`:** back-ups zijn versleuteld met het publieke certificaat van de opdrachtgever (`/etc/<app>/backup-cert.pem`,
  alleen-lezen gemount, alleen in de job-container). Ontbreekt het, dan faalt de back-up. De job meldt het archief als
  `OK <bestandsnaam>`; de naam past op een vast patroon (bijv. `<app>-<JJJJMMDD>t<UUMMSS>z[-label].<ext>.p7m`), anders
  wordt hij niet geëxporteerd. Een certificaat dat binnen 30 dagen verloopt, geeft `WARN cert-expires`.
- **`proxy`:**
  - `max_body` en `max_body_paths`: de grens op de body, per pad;
  - `headers`: `app` (de app zet zijn eigen security-headers, de proxy alleen HSTS) of `platform` (de proxy zet de
    standaardset);
  - `access_log`: `false`, of `true` met gemaskeerde IP's, zonder headers en query, 14 dagen;
  - `buffer_body`: niet voor openbare paden met grote bodies (de gedeelde proxy loopt dan vol). Zonder buffer moet de
    app zelf een lees-time-out hebben en een afgebroken body als fout behandelen;
  - `strip_client_ip: true` voor een app die het IP van de client niet nodig heeft. Wel nodig: `client_ip` met
    `trusted_proxy_env`; het platform vult die env-var met precies de ip-range van het proxynetwerk.

## 3. Wat het platform ervan maakt
- **Een compose-project per app**, met vaste hardening: `read_only`, alleen `/tmp` als tmpfs, `cap_drop: [ALL]`,
  `no-new-privileges`, `init`, geen core dumps, de limieten uit het manifest, een image op digest, geen gepubliceerde
  poorten, logrotatie, `env_file: /etc/<app>/app.env`.
- **De services** `app[-<env>]`, `job[-<env>]` en bij egress-jobs `job-egress[-<env>]`.
- **De netwerken** `<app>[-<env>]-proxy` (intern, vast subnet) en eventueel `<app>_egress[-<env>]`.
- **De volumes** `<app>[-<env>]-data` en `-backup`; voor grote data eventueel op een extra volume (een beslissing van
  het platform, niet van de app).
- **Een site-blok in de gedeelde proxy** volgens `proxy` in het manifest.
- **Systemd-timers** voor de jobs en het opschonen van logs.
- **Sudoers-regels:** de AI-gebruiker mag `<hm>-release <app> staging` (of `main`) en `… rollback staging`; productie,
  een expliciete sha, restore en jobs van de opdrachtgever alleen de opdrachtgever.

## 4. Afspraken
- **Het manifest en de Dockerfile komen uit een goedgekeurde kopie**, niet uit de sha die wordt uitgerold:
  - de app levert ze met een RFC op een sha op `main`;
  - na de CISO-review kopieert het platform ze naar zijn eigen repo, met de bron-sha en de sha256 van elk bestand;
  - `<hm>-install` installeert ze; `<hm>-release` bouwt de **code van de uitgerolde sha** met de **goedgekeurde**
    Dockerfile en controleert eerst de sha256's;
  - een `deploy/app.json` in de uitgerolde sha die afwijkt van de goedgekeurde, is een harde fout. Een afwijking is
    nooit een waarschuwing.
- **Productie:** de sha komt van de opdrachtgever, staat op `main` en is gelijk aan wat staging draait. Dezelfde sha met
  hetzelfde image is een no-op.
- **Eén lock per app** voor release, jobs, restore en het opschonen van logs.
- **Uid's, subnetten en netwerken** deelt het platform uit, uit één lijst in zijn repo.
- **De app test zichzelf** in de rootless Docker van de AI-gebruiker; het platform levert een testcompose die de
  productiecompose zo dicht mogelijk volgt.
- **Logs** van containers en van de scripts blijven hoogstens 14 dagen (of de termijn uit de ADR van het platform).
- **De metadata-dienst van de provider** is voor elk pakket uit een container geblokkeerd, ook via een egress-netwerk.
