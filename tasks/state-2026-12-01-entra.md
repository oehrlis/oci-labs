# Session State: oci-labs - 2026-12-01 (Entra ID OAuth)

Supersedes `state-2026-11-30-entra.md` (git rm, last content `git show 6cd5fc2:tasks/state-2026-11-30-entra.md`).
Eigener Strom neben `state-2026-11-24.md` (Hardening/MFA). Dritter Park am selben Tag (Abschluss-Park nach den
Nachmessungen 22-28).

Naechster Schritt: OCI-IAM-Vortest mit SAML-Foederation (Weg B fuer Ping); SQL Developer Desktop Thick ist erledigt.

## Done this session (2026-11-30 / 2026-12-01)

- Recherche Entra ID OAuth (19c/26ai), Client-Matrix, Grenzen, Vergleich Kerberos + CMU, Test-Tenant-Leitfaden
- Entra-Lab-Tenant (Azure free account, eigene Domain), DB-App, Client-App, zwei Testuser (Star Wars), Service
  Principal - IDs und Secrets in 1Password `secrets`, Tag `EntraID`
- oradba-labs seclab db26: TCPS ueber Image-Skript, Entra-Konfig per Hook, Container neu erzeugt, Port 1578
- Lab-Tests, Evidence Zeilen 1-22 (oradba-labs `docs/evidence/entra-oauth-2026-12/`): Browser-Login, Mapping,
  Audit = Object-ID, Service Principal, Session Limit Shared Schema, Proxy, Scheduler, DB-Link, Token-Ablauf,
  Leaver (gesperrter Principal: altes Token loggt weiter ein), CDB$ROOT-Vererbung (nein), ID-Token (abgewiesen),
  Data Pump (geht), macOS SQL*Plus (geht), SQL Developer Desktop 26.2 Thick (geht, jdbcoci 23.26.2,
  oradba-labs `2f5a5db`; macOS: jspawnhelper ausfuehrbar, java.library.path in product.conf, TNS_ADMIN)
- Evidence 23-28 (oradba-labs `27a759a`, `89c917b`): Toad macOS nur mit Token-Datei (Wine), Device Code von
  Security Defaults blockiert, SQL Developer for VS Code ueber TNS-Alias, gesperrter User wie Service Principal,
  Key-Cache ueberlebt Entra-Ausfall aber keinen PDB-Neustart, 19c (19.27) Login geht
- Doku nach oradba-labs: `docs/entra-oauth.md`, Evidence, Plan `tasks/plan-entra-setup-script.md`
- Kunde (nur Kundenordner): Einschaetzung, Protokoll, Wunschliste an Christian, Mail an Janine (beide gesendet)
- knowledge: beide Blogposts als Entwurf (Teil 1 publiziert 2026-12-08, Teil 2 2027-01-07); delphi: erste
  Erfassung committet, nicht gepusht (Gate Stefan)
- PKM: tkSE-Tasks aufgeraeumt, Zeit tkse 08-10, ausgefuehrte Prompts entfernt
- Blog neu geschnitten (Entscheid Stefan): 4 Fachposts + Einstieg, 2026-12-08 bis 2026-12-22, plus ein Artikel
  fuer das Red Stack Magazin - Auftrag an knowledge-a2 uebergeben
- Entscheid: kein Test im Accenture-Tenant (App-Registrierung, Admin Consent, deren Conditional Access) - Lab-Tenant
  bleibt, Gruppen und Conditional Access ueber die P2-Testversion
- Lokal aufgeraeumt: Toad-TNS-Dateien, Token-Datei; bleibt: `~/Applications/SQLDeveloper.app` (jspawnhelper +x),
  `java.library.path` in `~/.sqldeveloper/26.2.0/product.conf` (Backup `.bak-202612011421`), jdbc-azure im
  VS-Code-SQLcl

<!-- markdownlint-disable MD013 MD060 -->
## Pendenzen

| # | Was | Bis | Wer | Status |
|---|---|---|---|---|
| 1 | delphi: Nachtrag Evidence 16-22, dann Push nach Gate (4 Commits voraus), `prompts/delphi-entra-oauth-nachtrag.md` | 2026-12-03 | delphi-Session, Stefan (Gate) | offen |
| 2 | SQL Developer Desktop Thick-Treiber Detailtest (Evidence 22, oradba-labs `2f5a5db`), Ergebnis an knowledge und delphi | 2026-12-04 | Session + Stefan (GUI) | erledigt 2026-12-01 |
| 3 | Status-Rueckfrage tkSE (Christian, Janine), nur falls keine Rueckmeldung | 2026-12-07 | Stefan | offen |
| 4 | Blog-Serie (5 Posts, 2026-12-08 bis 2026-12-22) gegenlesen und publizieren - verbindliche Termine fuehrt knowledge (PKM-Tasks), 12-17 dort angepasst | 2026-12-22 | Stefan / knowledge | offen, Plan bestaetigt |
| 5 | Key-Cache und Entra-Ausfall (Evidence 27); Rest Cache-Dauer ohne Neustart als P3 im oradba-labs-Backlog | 2026-12-09 | Session | erledigt 2026-12-01 |
| 6 | OCI-IAM-Vortest mit SAML-Foederation (Weg B Ping), oci-labs `tasks/open-work.md` | 2026-12-11 | Session | offen |
| 7 | P2-Testversion Gruppen + Conditional Access, oradba-labs | 2026-12-16 | Session + Stefan | offen |
| 8 | Red Stack Magazin: Artikel aus der Serie schreiben und einfach einsenden (Vorpublikation im Blog ist ok) | - | knowledge, Stefan (senden) | offen |
| 9 | Entra-Setup-Skript, oradba-labs `tasks/plan-entra-setup-script.md` | 2027-01-15 | Session | offen |
| 10 | delphi: zweiter Nachtrag Evidence 22-28, `prompts/delphi-entra-oauth-nachtrag-2.md`, Push nach Gate | 2026-12-03 | delphi-Session, Stefan (Gate) | offen |
<!-- markdownlint-restore -->

## Open (P1)

- [ ] OCI-IAM-Vortest (Weg B Ping): Identity Domain, 26ai `OCI_IAM` + `IDENTITY_PROVIDER_OAUTH_CONFIG`, SQLcl
  `jdbc-oci`, SAML-Foederation; klaeren IAM auf ExaDB-D mit Data Guard, Lizenz Identity Domain (due: 2026-12-11)

## Open (P2)

- [ ] P2-Testversion Gruppen + Conditional Access (oradba-labs, due: 2026-12-16)

## To resume

```bash
cd ~/Repos/own/oehrlis/oradba-labs && git pull
sed -n '/^## Entra ID OAuth/,/^## Backlog/p' tasks/open-work.md
sed -n '/^## Results/,/^## Not measured/p' docs/evidence/entra-oauth-2026-12/README.md
```
