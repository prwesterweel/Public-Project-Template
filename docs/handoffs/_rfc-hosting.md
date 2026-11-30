# RFC <deel 1 | deel 2>: hosting van <app> op de VPS-Host-manager

**Van:** <app>-architect · **Aan:** architect van de VPS-Host-manager · **Datum:** JJJJ-MM-DD
**Opdrachtgever weet ervan:** ja

## Deel 1 — wat de app nodig heeft
- **Wat de app is:** <één alinea; wie gebruikt het; welke data (persoonsgegevens?)>
- **Omgevingen en hostnamen:** `main` | `staging` + `production`; <hostnamen>
- **Runtime:** <bijv. Node 24>, poort <…>, health-pad <…> (met sha: ja/nee)
- **Geheugen en cpu:** <mem_limit, pids_limit, cpus>, met de verwachte piek
- **Data en volumes:** <wat, hoe groot nu, verwachte groei>
- **Jobs:** <naam, wat, wie (timer, AI, opdrachtgever), egress ja/nee>
- **Back-ups:** <wat, hoe vaak, grootte>
- **Uitgaand verkeer:** <geen | hosts met de reden>
- **Proxywensen:** <body-grenzen per pad, headers app/platform, client-IP nodig?, streaming/uploads, access log>
- **CISO-punten voor het platform:** <uit de eigen CISO-review van het ontwerp, sectie "Voor de VPS-Host-manager">
- **Afwijkingen van het app-contract:** <geen | welke en waarom>

## Deel 2 — manifest en Dockerfile
- **Sha op `main`:** `<volledige sha>`
- **Bestanden:** `deploy/app.json`, `deploy/Dockerfile`, `deploy/Dockerfile.dockerignore`
- **Getest in de rootless Docker:** hardening, health met sha, een versleutelde back-up, een job zonder netwerk
  (<testcommando, uitkomst>)
- **Reserveringen van het platform verwerkt:** <uid's, netwerken, limieten uit het antwoord op deel 1>

## Antwoord van het platform
<door de architect van de VPS-Host-manager: reserveringen, voorwaarden, akkoord of vragen>
