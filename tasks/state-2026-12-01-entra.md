# Session State: oci-labs - 2026-12-01 (Entra ID OAuth)

Supersedes `state-2026-11-30-entra.md` (git rm, last content `git show 6cd5fc2:tasks/state-2026-11-30-entra.md`).
Eigener Strom neben `state-2026-11-24.md` (Hardening/MFA).

Naechster Schritt: OCI-IAM-Vortest mit SAML-Foederation (Weg B fuer Ping) im eigenen OCI-Tenant, Brief in tasks/open-work.md.

## Done this session (2026-11-30 / 2026-12-01)

- Recherche Entra ID OAuth (19c/26ai), Client-Matrix, Grenzen, Vergleich Kerberos + CMU, Test-Tenant-Leitfaden
- Entra-Lab-Tenant (Azure free account, eigene Domain), DB-App, Client-App, zwei Testuser (Star Wars), Service
  Principal - IDs und Secrets in 1Password `secrets`, Tag `EntraID`
- oradba-labs seclab db26: TCPS ueber Image-Skript (Hook `05_enable_tcps.sh`), Entra-Konfig (Hook
  `30_configure_entra_id_labpdb1.sh`), Container neu erzeugt, Port 1578
- Lab-Tests: Browser-Login (SQLcl, SQL*Plus macOS), exklusiv/geteilt, Audit = Object-ID, Service Principal,
  Session Limit Shared Schema, Proxy, Scheduler, DB-Link, Token-Ablauf (Session ueberlebt das Token)
- Doku nach oradba-labs umgezogen: `docs/entra-oauth.md`, `docs/evidence/entra-oauth-2026-12/` (17 Messungen),
  Plan `tasks/plan-entra-setup-script.md`; oci-labs `docs/runbook-entra-oauth.md` per git rm
- Kunde (nur Kundenordner): Einschaetzung, Protokoll 2026-11-30, Wunschliste an Christian, interne Mail an Janine
- PKM: tkSE-Tasks aufgeraeumt, Prompts fuer delphi und knowledge, Zeit tkse 08-10

<!-- markdownlint-disable MD013 MD060 -->
## Pendenzen

| # | Was | Bis | Wer | Status |
|---|---|---|---|---|
| 1 | OCI-IAM-Vortest mit SAML-Foederation (Weg B Ping), oci-labs `tasks/open-work.md` | 2026-12-11 | Session | offen |
| 2 | Status-Rueckfrage tkSE (Christian, Janine), nur falls keine Rueckmeldung | 2026-12-07 | Stefan | offen |
| 3 | delphi: Entra ID OAuth erfassen, `prompts/delphi-entra-oauth-capture.md` | 2026-12-05 | delphi-Session | laeuft |
| 4 | Blogposts Setup / Lab-Test, `prompts/knowledge-entra-blogpost-*.md` | 2026-12-12 / 2026-12-19 | knowledge-Session | offen |
| 5 | P2-Testversion Gruppen + Conditional Access, oradba-labs `tasks/open-work.md` | 2026-12-16 | Session | offen |
| 6 | Entra-Setup-Skript, oradba-labs `tasks/plan-entra-setup-script.md` | 2027-01-15 | Session | offen |
<!-- markdownlint-restore -->

## Open (P1)

- [ ] OCI-IAM-Vortest (Weg B Ping): Identity Domain, 26ai `OCI_IAM` + `IDENTITY_PROVIDER_OAUTH_CONFIG`, SQLcl
  `jdbc-oci`, SAML-Foederation; klaeren IAM auf ExaDB-D mit Data Guard, Lizenz Identity Domain (due: 2026-12-11)

## Open (P2)

- [ ] P2-Testversion im Lab-Tenant: Gruppe auf App Role, Conditional Access (oradba-labs, due: 2026-12-16)
- [ ] Blogposts und delphi-Erfassung (PKM-Tasks mit Start-Prompts)

## To resume

```bash
cd ~/Repos/own/oehrlis/oci-labs
sed -n '/## Entra ID OAuth - OCI part/,/## Planned/p' tasks/open-work.md
sed -n '1,40p' ~/Repos/own/oehrlis/oradba-labs/docs/evidence/entra-oauth-2026-12/README.md
```
