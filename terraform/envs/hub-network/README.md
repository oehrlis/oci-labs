# OCI Hub Network - Terraform

Provisions a hub VCN with gateways, DRG, route tables, NSGs and subnets. Optional on-premises networks are
routed via the DRG (see [site2site-vpn](../site2site-vpn/README.md)).

## What gets created

- **Hub VCN** with DNS label `oradba`
- **Gateways**: Internet, NAT, Service, DRG (for IPSec)
- **DRG attachment** to the hub VCN
- **Route tables**: public (IGW) and private (NAT, Service Gateway)
- **NSGs**: bastion (SSH) and database (Oracle Net 1521-1522), ingress only from `onprem_cidrs`
- **Subnets**: public (`10.0.0.0/24`) and private (`10.0.1.0/24`)

## On-premises routing

`onprem_cidrs` (default `[]`) adds one DRG route per CIDR to both route tables and one SSH and one Oracle Net
ingress rule per CIDR to the NSGs. With the empty default no on-premises route or rule exists.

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
