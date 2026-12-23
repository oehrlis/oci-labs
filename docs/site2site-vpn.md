# OCI Site2Site VPN

> **Untested:** no `terraform apply` of the VPN module is documented yet; the parameters below are those of the
> former stack.

IPSec Site2Site VPN between an on-premises network and the hub DRG of the lab tenant. Terraform: module
[site2site_vpn](../terraform/modules/site2site_vpn/README.md), example stack `terraform/envs/site2site-vpn`; the
hub network is the module [hub_network](../terraform/modules/hub_network/README.md). The whole flow from an empty
tenancy is in [landing-zone.md](landing-zone.md). The configuration of the on-premises router is vendor specific
and not part of this repository.

```text
On-premises network (onprem_cidrs)
    <-> IPSec IKEv2, route based, static routing
OCI DRG
    ├── Hub VCN (10.0.0.0/16)
    └── Lab VCNs (10.19.0.0/16, envs/*)
```

## Tunnel parameters

OCI always provisions two tunnels for redundancy. Both are configured with the OCI defaults:

| Parameter | Value |
| --- | --- |
| IKE version | IKEv2 |
| IKE encryption / hash / DH group | AES-256 / SHA256 / 14 (as agreed with the router) |
| IKE lifetime | 28800 s |
| ESP encryption / hash | AES-256 / SHA256 |
| ESP DH group (PFS) | 5 (OCI default) |
| ESP lifetime | 3600 s |
| VPN method / routing | route based / static |

- `onprem_cidrs` are the static routes towards the on-premises side, `oci_cidrs` the remote networks the router
  must route into the tunnels.
- Give the two tunnels different route priorities on the router (primary and failover); both tunnels are UP,
  traffic uses the preferred one.
- The ESP DH group of the router must match the OCI default (group 5) even if IKE uses group 14.

## Operation

```bash
cd terraform/envs/site2site-vpn
export TF_VAR_shared_secret="$(op read "op://<vault>/<item>/password")"
terraform output router_config               # OCI VPN endpoints, local and remote networks for the router
```

Tunnel state:

```bash
oci network ip-sec-tunnel list --ipsc-id <ipsec-connection-ocid> --query 'data[*].{ip:"vpn-ip",status:status}'
```

### Changed public IP of the on-premises router

An ISP-assigned public IP changes the CPE address and breaks the tunnels. Update in this order:

1. `cpe_ip_address` in `terraform.tfvars`, then `terraform apply` (CPE and local identifier)
2. The local authentication ID of the router, if it uses the public IP as IKE identifier
3. Restart the IPSec service on the router and check that both tunnels are UP

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `AUTH_FAILED` in the router log | Pre-shared key mismatch or changed public IP | Check the key, update CPE IP and local ID |
| Phase 1 up, phase 2 down | DH group mismatch | Set the ESP DH group on the router to 5 |
| Tunnel up, no traffic | Route missing | Check DRG route tables and the VCN route tables |
| Tunnel down after weeks | Public IP changed | Run the IP change steps above |
| Router behind NAT | IKE identifier is the private WAN address | Set the local ID explicitly to the public IP |
