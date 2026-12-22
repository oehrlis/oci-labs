# OCI Site2Site VPN - Terraform

Provisions an IPSec Site2Site VPN (IKEv2, static routing) between the hub DRG and an on-premises IPSec router.
Parameters, operation and troubleshooting: [docs/site2site-vpn.md](../../../docs/site2site-vpn.md).

```text
On-premises network (onprem_cidrs)
    <-> IPSec IKEv2, two tunnels
OCI DRG
    <-> Hub VCN (10.0.0.0/16)
```

## What gets created

- **CPE** - customer premises equipment object for the on-premises router (`cpe_ip_address`)
- **IPSec connection** with two redundant tunnels
- **Tunnel configuration** - IKEv2, static routing, PFS enabled, OCI default crypto parameters

## Usage

```bash
cd terraform/envs/site2site-vpn
cp terraform.tfvars.example terraform.tfvars   # git-ignored
# network_compartment_id: envs/landing-zone output, drg_id: envs/hub-network output

# Pre-shared key via environment, never in tfvars
export TF_VAR_shared_secret="$(op read "op://<vault>/<item>/password")"

terraform init
terraform plan
terraform apply
terraform output tunnel1_ip
terraform output tunnel2_ip
```

## After apply

Configure the on-premises router with the two OCI tunnel IPs, the same pre-shared key, the OCI CIDRs as remote
networks (`oci_cidrs`) and the on-premises CIDRs as local networks (`onprem_cidrs`).
