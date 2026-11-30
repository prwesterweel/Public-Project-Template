# Patroon: accounts en beheer (alleen voor projecten met logins)

Standaard voor elke app waarin mensen inloggen. Houd dit bestand alleen als het project logins heeft; leg in een ADR
vast wat je overneemt en waar je afwijkt. Gedestilleerd uit eerdere projecten, met hun CISO-reviews.

## Regels
- **Inloggen met passkeys** (WebAuthn). Geen wachtwoorden en geen TOTP, tenzij de opdrachtgever in de intake anders kiest.
- **Een apart beheersaccount, alleen voor beheer.** De opdrachtgever werkt dagelijks met een gewoon account. Het beheersaccount
  is het waardevolste doelwit; gebruik het alleen als het nodig is.
- **Sessies:** 30 dagen absoluut, 7 dagen bij inactiviteit. De rol komt bij elk verzoek uit de database, niet uit de
  sessie of een cookie.
- **Het eerste beheersaccount ontstaat buiten de web-API,** via een terminal-job die alleen de opdrachtgever kan starten. Daarna
  zit het gewone beheer in de app.
- **Een tweede beheerder en het herstel van een beheersaccount gaan alleen via de job.** Een overgenomen
  beheersessie kan zo geen beheerder bijmaken of overnemen.

## Enroll-links (uitnodigen, eerste account, herstel)
- 256 bit willekeurig, en het token staat in het **fragment** (`…/enroll#<token>`). Zo komt het bij het openen niet
  bij de server of in logs.
- Alleen de hash wordt opgeslagen. De link is 24 uur geldig en één keer te gebruiken. Een GET verbruikt niets; het
  token vervalt pas bij een geslaagde registratie.
- Een nieuwe link voor hetzelfde doel maakt een oudere link ongeldig.
- De weergavenaam vult de nieuwe gebruiker zelf in op de enroll-pagina. De job en de link bevatten geen
  persoonsgegevens.

## Het eerste beheersaccount (VPS-route, zie `docs/hosting/vps-docker.md`)
1. Het manifest heeft `first_release: {"mode": "stop-when-empty", "data_marker": "…"}`. De eerste release start de app
   niet op een leeg volume.
2. De opdrachtgever draait de job `init-data` (schema en markering).
3. De opdrachtgever draait de job `accounts` en kiest "1 Eerste beheersaccount". Dat geeft een enroll-link op diens terminal.
4. De opdrachtgever opent de link, registreert een passkey, en de volgende release start de app.

De app, `backup` en `prune` weigeren een volume zonder markering (fail closed).

**De job `accounts`** (in `deploy/app.json`: `"who": "owner"`, `"stdout": "terminal-only"`):
- **geen argumenten**; elk argument geeft `ERROR unknown_option`;
- een menu op stdin. Stdin is een pipe, geen TTY. Een lege of gesloten stdin geeft `ERROR no_input`, en dan wordt er
  niets geschreven. De poort is wie de job mag starten (`who: owner`, afgedwongen door `<hm>-release`), niet een
  isTTY-controle;
- **1 Eerste beheersaccount:** maakt alleen een link zolang er nog geen beheerder is (anders `admin_exists`), binnen
  een transactie;
- **2 Beheerder herstellen** (de noodweg): toont de beheersaccounts met id, status, datums en het aantal passkeys.
  De opdrachtgever kiest een id en krijgt een nieuwe link voor hetzelfde account, eventueel met het intrekken van alle passkeys en
  sessies. Een geblokkeerd account krijgt geen link (`user_blocked`);
- de link gaat alleen naar stdout. Op stderr staat alleen `OK accounts` of `ERROR <vaste code>`, en er wordt niets
  gelogd;
- de link is een geheim: de opdrachtgever draait de job in een eigen terminal, nooit met `!` in een AI-sessie
  (CLAUDE.md §6). De architect vraagt de stap aan bij de VPS-Host-manager.

Bij een andere hosting geldt hetzelfde: een commando dat alleen de opdrachtgever op de server kan starten, zonder
argumenten, met de link alleen op diens scherm.

## Beheer in de app
- **Routes** `/api/admin/*`, alleen voor de rol `admin`.
- **Elke muterende route vraagt een step-up:** een passkey-verificatie van hoogstens 5 minuten oud. Een test loopt
  alle niet-GET-routes uit de routetabel langs en eist 401 `reauth_required`.
- **Lezen kan zonder step-up,** onder drie voorwaarden:
  - een leesantwoord bevat nooit een token, link of hash;
  - een link staat alleen in het antwoord op de POST die hem maakt;
  - de muterende routes houden de step-up.
- **Wat de beheerder kan:**
  - leden uitnodigen (een link met een notitie voor zichzelf);
  - openstaande links bekijken en intrekken;
  - de gebruikerslijst bekijken;
  - blokkeren en deblokkeren (de sessies vervallen direct; zichzelf blokkeren kan niet);
  - een herstellink voor een **lid** maken, eventueel met het intrekken van alle passkeys en sessies.
- **Wat de web-API niet kan:** een tweede beheerder uitnodigen (403), en een herstellink voor een beheersaccount maken
  (409 `target_is_admin`).
- **Inzage van de beheerder:** standaard alleen namen, aantallen en status, **geen inhoud** van gebruikers (§6 van
  `CLAUDE.md`). Ruimere inzage is een keuze van de opdrachtgever per project, in een ADR. Elke inzage in inhoud geeft dan een
  auditregel (bijv. één per object per dag).
- **Auditlog** van elke beheeractie: wie, wat, welk object en wanneer, zonder inhoud.

## Valkuilen
- **Begrens challenges per eigenaar.** Bij een gedeelde pool kon een lid de step-up-challenge van de beheerder
  verdringen, en daarmee voorkomen dat de beheerder dat lid blokkeerde (uit een eerdere CISO-review).
- **Geen globale rate limit op login en enroll.** Een globale grens kan de beheerder buitensluiten. De tokens zijn
  256 bit en gehasht, dus raden helpt niet.
- Laat de CISO het accountmodel toetsen vóór er code is (CLAUDE.md §8).
