# Site-to-Site VPN module

> **Untested:** no `terraform apply` of this module is documented yet. `terraform validate` passes.

IPSec Site-to-Site VPN between a DRG and an on-premises IPSec router: CPE object, IPSec connection with static
routes and the two tunnels OCI always creates, configured with IKEv2, static routing, PFS and the OCI default
crypto parameters. Operation and troubleshooting: [docs/site2site-vpn.md](../../../docs/site2site-vpn.md).

## What gets created

| Resource | Default name | Address in the module |
| --- | --- | --- |
| CPE | `cpe-<name_core>-<site_name>-01` | `oci_core_cpe.onprem` |
| IPSec connection | `ipsec-<name_core>-<site_name>-01` | `oci_core_ipsec.onprem` |
| Tunnel 1 / 2 | `ipsec-<name_core>-<site_name>-t1` / `-t2` | `oci_core_ipsec_connection_tunnel_management.tunnel1` / `.tunnel2` |

## Secret handling

- `shared_secret` has no default and is `sensitive`; set it from a secret store:
  `export TF_VAR_shared_secret="$(op read "op://<vault>/<item>/password")"`. Never in a tfvars file
- OCI accepts letters, digits and spaces only (up to 255 characters); the validation checks that before the API does
- The key is stored in the Terraform state in clear text - the state backend must be private and encrypted
- `tunnel1_shared_secret` is `sensitive`; `router_config` carries no secret

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `compartment_ocid` | string | - | Compartment of CPE and IPSec connection (landing zone network compartment) |
| `drg_id` | string | - | DRG that terminates the VPN (`hub_network` output `drg_id`) |
| `name_core` | string | - | Core of the names, e.g. `zrh-lab-hub` |
| `site_name` | string | `onprem` | Component field for the on-premises site |
| `freeform_tags` | map(string) | `{}` | Tags on CPE and IPSec connection |
| `cpe_ip_address` | string | - | Public IPv4 of the on-premises router, also the IKE local identifier |
| `cpe_device_shape_id` | string | `null` | CPE device shape; `null` = first shape OCI returns |
| `onprem_cidrs` | list(string) | - | On-premises networks, static routes of the connection (at least one) |
| `oci_cidrs` | list(string) | `[]` | OCI networks the router sends into the tunnels; only passed to `router_config` |
| `shared_secret` | string, sensitive | - | Pre-shared key of both tunnels |
| `names` | map(string) | `{}` | Name overrides with the keys `cpe`, `ipsec`, `tunnel_1`, `tunnel_2` |

## Outputs

| Name | Description |
| --- | --- |
| `cpe_id`, `ipsec_id` | OCIDs |
| `tunnel1_ip`, `tunnel2_ip` | OCI VPN endpoints - peer addresses on the router |
| `router_config` | Peers, local networks (`onprem_cidrs`), remote networks (`oci_cidrs`), IKE version, routing |
| `tunnel1_shared_secret` | Key as stored by OCI, sensitive |
| `names` | Effective display names |

## Example

```hcl
module "site2site_vpn" {
  source           = "../../modules/site2site_vpn"
  compartment_ocid = module.landing_zone.compartment_ids["network"]
  drg_id           = module.hub_network.drg_id
  name_core        = module.naming.lab_name_core # zrh-lab-hub -> cpe-zrh-lab-hub-onprem-01
  cpe_ip_address   = "203.0.113.10"              # documentation range as placeholder
  onprem_cidrs     = ["192.0.2.0/24"]
  oci_cidrs        = [module.hub_network.vcn_cidr]
  shared_secret    = var.shared_secret           # TF_VAR_shared_secret
}
```

The thin example stack is [envs/site2site-vpn](../../envs/site2site-vpn/README.md).

## Limits

- Static routing only, no BGP; one CPE, one connection
- The CPE needs a fixed public IPv4. A changed address breaks both tunnels until `cpe_ip_address` is updated and
  applied (docs/site2site-vpn.md, "Changed public IP")
- The router configuration is vendor specific and not part of the module
- The tunnels are read via a data source after the connection exists; the plan of a fresh deployment shows their
  IDs as known after apply
