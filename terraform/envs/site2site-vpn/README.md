# OCI Site-to-Site VPN - example stack

> **Untested:** no `terraform apply` of this stack is documented yet. `terraform validate` passes.

Thin example around [modules/naming](../../modules/naming/README.md) and
[modules/site2site_vpn](../../modules/site2site_vpn/README.md): CPE and IPSec connection (IKEv2, static routing)
with two tunnels between the hub DRG and an on-premises IPSec router. Parameters, operation and troubleshooting:
[docs/site2site-vpn.md](../../../docs/site2site-vpn.md).

```text
On-premises network (onprem_cidrs)
    <-> IPSec IKEv2, two tunnels
OCI DRG
    <-> Hub VCN (10.0.0.0/16)
```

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
terraform output router_config                 # peers, local and remote networks for the router
```

The pre-shared key is stored in the Terraform state in clear text - keep the state private and encrypted.
