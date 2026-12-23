# OCI Landing Zone - example stack

> **Untested:** no `terraform apply` of this stack is documented yet. `terraform validate` passes.

Thin example around [modules/landing_zone](../../modules/landing_zone/README.md): compartments, IAM groups and
policies, tag namespace. Walkthrough from an empty tenancy to the VPN tunnel:
[docs/landing-zone.md](../../../docs/landing-zone.md). Adopting existing resources:
[docs/landing-zone-adoption.md](../../../docs/landing-zone-adoption.md).

## Usage

```bash
cd terraform/envs/landing-zone
cp terraform.tfvars.example terraform.tfvars   # git-ignored, fill in tenancy values
terraform init
terraform plan
terraform apply
terraform output compartment_ids               # network compartment for hub-network and site2site-vpn
```
