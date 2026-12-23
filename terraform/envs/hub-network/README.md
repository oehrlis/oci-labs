# OCI Hub Network - example stack

> **Untested:** no `terraform apply` of this stack is documented yet. `terraform validate` passes.

Thin example around [modules/naming](../../modules/naming/README.md) and
[modules/hub_network](../../modules/hub_network/README.md): hub VCN with Internet, NAT and Service Gateway, DRG,
route tables, NSGs and a public and a private subnet. Names follow the OCI naming rule: `eu-zurich-1`, `lab`, `hub`
give `vcn-zrh-lab-hub-01`, `sn-zrh-lab-hub-public-01`. On-premises networks in `onprem_cidrs` are routed via the
DRG (see [site2site-vpn](../site2site-vpn/README.md)).

## Usage

```bash
cd terraform/envs/hub-network
cp terraform.tfvars.example terraform.tfvars   # git-ignored
# network_compartment_id: terraform output compartment_ids of envs/landing-zone
terraform init
terraform plan
terraform apply
terraform output drg_id                        # needed by site2site-vpn
```
