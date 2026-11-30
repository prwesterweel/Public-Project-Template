# Platformproject: de VPS-Host-manager

Alleen voor een **platformproject**: het project dat alle apps op één VPS host. Een app-project leest
`docs/hosting/vps-docker.md`. Het contract tussen beide staat in `docs/hosting/app-contract.md`; het platform neemt
dat over als zijn eigen spec.

In dit bestand: `<hm>` is het voorvoegsel van de root-scripts (`<hm>-release`, `<hm>-install`, `<hm>-status`,
`<hm>-proxy`), `<app>` is een gehoste app, en "de AI-gebruiker" is de gebruiker (bijv. `claude`) waaronder de
Claude-sessies op de host draaien.

## 1. Wat het platform levert
- **Het app-contract.** Een app levert broncode, een `Dockerfile` en een manifest (`deploy/app.json`); het platform
  maakt de rest. Een app schrijft geen compose, geen proxyconfig en geen units, zodat de hardening voor elke app gelijk
  is.
- **Een gesloten manifest-schema met harde grenzen** (`app-contract.md` §2). Zet alle grenzen in de spec vóór de eerste
  app: een app die er later tegenaan loopt, moet een nieuwe versie leveren.
- **Eén gedeelde reverse proxy**, als eigen compose-project, de enige die 80 en 443 publiceert.
  - Eén site-blok per hostnaam, gegenereerd uit een vaste vorm, met vaste snippets voor de headers (HSTS,
    `Server`/`Via` eraf) en voor streaming zonder buffer.
  - De client-IP-headers worden gestript, tenzij de app iets anders afspreekt.
  - Een wijziging voor de ene app laat de blokken van de andere apps **byte voor byte gelijk**; de tests bewijzen dat.
- **Een compose-project per app** met vaste hardening (`app-contract.md` §3). Geheimen alleen uit
  `/etc/<app>/app.env` (root, 600).
- **Netwerken:** per app en omgeving één intern netwerk naar de proxy, met een **vast subnet en een vast proxy-IP**, uit
  één lijst in de repo. Uitgaand verkeer via een apart netwerk per omgeving. Aanbevolen volgende stap: een egress-proxy
  met een allowlist per app.
- **Vaste root-scripts:**
  - `<hm>-release <app> <env> [sha]`: build, policy, health met de sha, rollback, jobs en back-up-export;
  - `<hm>-install <sha>`: zet scripts, units, sudoers en app-configs neer vanaf een gereviewde sha;
  - `<hm>-status`: alleen lezen, uit een vaste lijst bronnen;
  - `<hm>-proxy networks|reload|rollback`: met validatie, health per site en een automatische terugval.
- **Sudoers met letterlijke argumenten, zonder jokers.** De AI-gebruiker krijgt per app alleen
  `<hm>-release <app> staging` en `<hm>-release <app> rollback staging` (of `main`). De scripts gooien de omgeving van
  de aanroeper weg. Geen docker-groep, en via sudo geen `systemctl`, `journalctl`, shell of editor.
- **Een outputfilter.** Output van een app-image is onvertrouwd. De AI-sessie en de journal zien een regel alleen als
  die in zijn geheel op een vaste allowlist past (`app-contract.md` §2). De volledige output ziet alleen de
  opdrachtgever; de laatste run staat root-only op tmpfs.
- **Back-ups:** versleuteld met het publieke certificaat van de opdrachtgever, bij elke release en met een timer per
  app, geëxporteerd naar een vaste map. Het platform bewaart nooit een private sleutel. Regel ook een kopie buiten de
  VPS.
- **Timers** zijn systemd-units van het platform, geen cron in containers. Een timer start nooit een job die alleen de
  opdrachtgever mag draaien.

## 2. Vertrouwensmodel
- **De AI-sessies hebben nooit root.** Root-stappen doet de opdrachtgever, met commando's van de platformarchitect.
- **Root draait alleen code uit een root-eigen clone, op een volledige, getypte sha.** De install haalt alles uit die
  clone, en de opdrachtgever bevestigt met een getypte zin. Verandert het install-script zelf, dan controleert het
  zichzelf tegen de versie op de sha; de opdrachtgever haalt het dan uit de root-clone (`git show <sha>:…`), nooit uit
  de checkout van de AI-gebruiker.
- **Het platform keurt het manifest en de Dockerfile van elke app goed**, als kopie met sha256's. De release weigert een
  afwijking. Een wijziging in wat een app mag (egress, limieten, jobs) is dus altijd een review door het platform.
- **De CISO toetst vóór elke install van een root-script en vóór elke wijziging die alle sites raakt.** Het rapport gaat
  eerst naar de opdrachtgever; het oordeel is "ja", "ja, met voorwaarden" of "nee", en de voorwaarden komen in het
  draaiboek.
- **Geheimen alleen in `/etc/<app>/` (root, 600).** De AI leest nooit `/etc/<app>/`, `.env*` of app-data. Een token maakt
  de opdrachtgever zelf aan; het komt nooit op het scherm van de AI.
- **Per app één deploy key, alleen lezen**, aangemaakt door de install. De eerste install toont de publieke sleutel en
  slaat die app over; daarna draait de opdrachtgever de install opnieuw.

## 3. RFC's en de acties van de opdrachtgever
- **Een app vraagt hosting aan met een RFC** aan de platformarchitect (sjabloon: `docs/handoffs/_rfc-hosting.md`).
  - Deel 1: wat de app is, de hostnamen, het geheugen, het uitgaande verkeer, de data, de jobs en de back-ups.
  - Deel 2: het manifest en de Dockerfile op een sha.
  - Het platform antwoordt met de reserveringen (uid's, netwerken, subnetten, limieten). Daarna volgen de goedkeuring,
    de coder, de CISO en een draaiboek.
- **De opdrachtgever voert op de host alleen commando's uit die van het platform komen**: installs,
  productie-releases, restores, jobs van de opdrachtgever, `/etc/<app>/`, deploy keys, DNS en de firewall.
  App-architecten vragen het aan het platform; dat controleert de stap en geeft één commando, met wat je moet zien en
  de terugweg.
- **Een draaiboek per invoering** (sjabloon: `docs/ops/_draaiboek.md`), met per stap de rol, het commando, "Verwacht"
  en "Terug", en bovenaan "Jouw besluiten".
- **Een reload van de proxy** kondig je vooraf aan bij alle apps; de uitkomst meld je achteraf.

## 4. Volgorde: van kale VPS tot eerste app
| Stap | Wie | Wat |
|---|---|---|
| 1 | opdrachtgever | VPS bij de provider, SSH-sleutels, een AI-gebruiker zonder sudo, DNS (A-records), firewall met alleen SSH, 80 en 443 (van buitenaf controleren: de rest "filtered") |
| 2 | architect | de ADR's hieronder, de spec "app-contract" (uit `app-contract.md`), en een toegangsdocument voor de AI-gebruiker (wat die mag) |
| 3 | coder | `<hm>-install`, `<hm>-release`, `<hm>-status`, `<hm>-proxy`, de sudoers, de units en de compose-policy, met tests (smoke in de rootless Docker op een testsubnet) |
| 4 | CISO | review van alle root-scripts en de sudoers |
| 5 | opdrachtgever | de eerste install via een bootstrap uit de root-clone, met een getypte sha |
| 6 | architect | `<hm>-proxy networks` en `<hm>-proxy reload`, met health per site |
| 7 | app-architect → architect | RFC deel 1 en 2; daarna goedkeuren, coder, CISO en draaiboek |
| 8 | opdrachtgever | mappen, `/etc/<app>/`, de deploy key, de install en de eerste release; daarna doet de AI de staging-releases zelf |

ADR's die zo'n project minimaal nodig heeft:
1. het platform beheert de proxy en de host;
2. het platform host alle apps, volgens het app-contract;
3. alle acties van de opdrachtgever op de host lopen via het platform;
4. uitgaand verkeer van apps: eerst gescheiden netwerken per omgeving, later een egress-proxy met een allowlist.

Neemt het platform een bestaande inrichting over, dan komt er ook een ADR over de overname, en een draaiboek dat de
oude timers en scripts uitzet (`CLAUDE.md` §8).

## 5. Tests (eigenschappen, geen vaste scripts)
- De config van andere apps blijft byte voor byte gelijk bij een wijziging voor één app.
- Een manifest buiten het schema of de grenzen wordt geweigerd; een afwijking van de goedgekeurde kopie ook.
- Het outputfilter laat nep-"geheime" inhoud niet door.
- De hardening staat in de gegenereerde compose (read-only, geen capabilities, limieten, geen poorten).
- Een lege eerste release start de app niet; een restore op een lege omgeving werkt.
- Een vertrouwde proxy: alleen de ip-range van het eigen proxynetwerk.
- Negatieve sudo-tests als de AI-gebruiker: alles buiten de letterlijke regels faalt.

## 6. Lessen
- **Root-commando's in een instructie gebruiken alleen paden die van root zijn en die de opdrachtgever heeft.** Een pad
  in de home van de AI-gebruiker faalt, of is onveilig.
- **Een terugval mag niet verwijzen naar iets dat kan verdwijnen.** Controleer vóór een proxy-reload ook de set waar de
  proxy naar terugvalt, niet alleen wat er nu draait. Haal verwijzingen naar oude netwerken weg zodra die stack weg is.
- **Vaste subnetten en proxy-IP's vanaf dag één**: apps leggen ze vast in hun eigen afspraken (bijv. vertrouwde proxies).
- **Geheugen is de schaarste.** Zonder swap is de som van alle limieten plus de builds plus de AI-sessies de echte grens.
  Leg per app het restrisico vast en laat de opdrachtgever het aanvaarden.
- **De rootschijf is krap.** Data en back-ups horen op een apart volume; ruim de build-cache van de rootless Docker op.
- **Een eerste install met een nieuwe app slaat die app over** (de deploy key bestaat nog niet). Zet de tweede run in
  het draaiboek.
- **Test een body-grens met een body die groot genoeg is.** Een app met een vroege auth-check antwoordt al voordat de
  proxy de body leest.
