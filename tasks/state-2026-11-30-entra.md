# Session State: oci-labs - 2026-11-30 (Entra ID OAuth)

Eigener Strom neben `state-2026-11-24.md` (Hardening/MFA), ersetzt ihn nicht.

Naechster Schritt: Entra-Testtenant anlegen (Stefan), dann Lab-Durchstich seclab db26 nach Runbook "Lab plan".

## Done this session

- Recherche Oracle-DB-Anmeldung per Entra ID OAuth2 (19c + 26ai): Voraussetzungen, Entra-Seite, Client-Matrix
  (12 Clients), Grenzen, Audit-Sicht, Vergleich Kerberos + CMU - alles mit Quellen, Unbelegtes als Annahme
- `docs/runbook-entra-oauth.md` + CHANGELOG, gepusht (`dfaa88b`)
- Kunden-Einschaetzung (1 Seite) im Kundenordner `30_Delivery/2026-11-30-entra-oauth-einschaetzung.md` - nicht im Repo
- Entscheide: Lab-Basis seclab db26 mit TCPS ueber `setup/`-Hooks (Stefan 2026-11-30); nie den Accenture-Tenant;
  "Manage tenants > Create" geht nur aus einem bezahlten Tenant

<!-- markdownlint-disable MD013 MD060 -->
## Pendenzen

| # | Was | Bis | Wer | Status |
|---|---|---|---|---|
| 1 | Entra-Testtenant: aus bezahltem oradba.ch-M365 neuen Tenant anlegen, sonst Azure Free Account; dann `az login --tenant <tenant> --allow-no-subscriptions` | - | Stefan | offen |
| 2 | Lab-Durchstich seclab db26: TCPS-Wallet/Listener 2484, Parameter, Mapping, VS Code/SQLcl Browser-Login, Audit-Werte | nach 1 | Session | wartet auf Tenant |
| 3 | Audit-Identitaet (EXTERNAL_USERID u.a.) im Lab belegen und Runbook nachziehen | nach 2 | Session | offen |
<!-- markdownlint-restore -->

## Open (P1)

- [ ] keine

## Open (P2)

- [ ] Entra-Lab-Durchstich auf seclab db26 (oradba-labs, eigener Branch) - wartet auf Testtenant
- [ ] Runbook nach dem Lab: Annahmen (Audit-Werte, Session nach Token-Ablauf, DB-Links, Scheduler) durch Messwerte ersetzen

## To resume

```bash
cd ~/Repos/own/oehrlis/oci-labs
sed -n '/^## Lab plan/,/^## Sources/p' docs/runbook-entra-oauth.md
az login --tenant <tenant> --allow-no-subscriptions
```
