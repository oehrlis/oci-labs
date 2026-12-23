# Hub network module

> **Untested:** no `terraform apply` of this module is documented yet. `terraform validate` passes.

Hub VCN of a lab tenancy: Internet, NAT and Service Gateway, a DRG with its VCN attachment, public and private
route tables, a bastion and a database NSG, a public and a private subnet. On-premises networks in `onprem_cidrs`
are routed via the DRG and are the only ingress sources of the two NSGs. The VPN itself is the
[site2site_vpn module](../site2site_vpn/README.md); lab VCNs built with the [network module](../network/README.md)
attach to the same DRG (`drg_id`).

Why not the network module: that one builds lab VCNs with security lists, four or more subnets and flow logs and
attaches to an existing DRG. The hub creates the DRG, uses NSGs and has two subnets - a different resource set
with different addresses.

## What gets created

| Resource | Default name | Address in the module |
| --- | --- | --- |
| VCN | `vcn-<name_core>-01` | `oci_core_vcn.hub` |
| Internet / NAT / Service Gateway | `igw-`, `ngw-`, `sgw-<name_core>-01` | `oci_core_internet_gateway.hub`, `oci_core_nat_gateway.hub`, `oci_core_service_gateway.hub` |
| DRG and attachment | `drg-`, `drga-<name_core>-01` | `oci_core_drg.hub`, `oci_core_drg_attachment.hub` |
| Route tables | `rtb-<name_core>-public-01`, `-private-01` | `oci_core_route_table.public`, `.private` |
| NSGs | `nsg-<name_core>-bastion-01`, `-db-01` | `oci_core_network_security_group.bastion`, `.database` |
| NSG rules | - | `oci_core_network_security_group_security_rule.bastion_ssh_onprem["<cidr>"]`, `.db_oracle_onprem["<cidr>"]`, `.bastion_egress`, `.db_egress` |
| Subnets | `sn-<name_core>-public-01`, `-private-01` | `oci_core_subnet.public`, `.private` |

Routes: public = `0.0.0.0/0` via IGW, private = `0.0.0.0/0` via NAT plus all Oracle services via the Service
Gateway; both get one DRG route per `onprem_cidrs` entry. NSG ingress per on-premises CIDR: SSH 22 (bastion),
Oracle Net 1521-1522 (database). Egress is open on both NSGs. The private subnet prohibits public IPs.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `compartment_ocid` | string | - | Compartment for all hub resources (landing zone network compartment) |
| `name_core` | string | - | Core of the names, e.g. `zrh-lab-hub` (naming module `lab_name_core`) |
| `freeform_tags` | map(string) | `{}` | Tags on every resource |
| `vcn_cidr` | string | `10.0.0.0/16` | Hub VCN CIDR |
| `public_subnet_cidr` | string | `10.0.0.0/24` | Public subnet |
| `private_subnet_cidr` | string | `10.0.1.0/24` | Private subnet |
| `onprem_cidrs` | list(string) | `[]` | On-premises networks behind the DRG; empty = no route, no NSG ingress |
| `vcn_dns_label` | string | `hub` | VCN DNS label; a change replaces the VCN |
| `public_subnet_dns_label` | string | `public` | A change replaces the subnet |
| `private_subnet_dns_label` | string | `private` | A change replaces the subnet |
| `names` | map(string) | `{}` | Name overrides with the keys `vcn`, `internet_gateway`, `nat_gateway`, `service_gateway`, `drg`, `drg_attachment`, `route_table_public`, `route_table_private`, `nsg_bastion`, `nsg_database`, `subnet_public`, `subnet_private` |

## Outputs

| Name | Description |
| --- | --- |
| `vcn_id`, `vcn_cidr` | Hub VCN |
| `drg_id`, `drg_attachment_id` | DRG - input of `site2site_vpn` and of lab VCNs |
| `public_subnet_id`, `private_subnet_id` | Subnets |
| `route_table_ids` | Map `public`, `private` -> OCID |
| `nsg_bastion_id`, `nsg_database_id` | NSGs for bastion hosts and databases |
| `names` | Effective display names |

## Example

```hcl
module "naming" {
  source           = "../../modules/naming"
  name_scheme      = "oci"
  region_key       = "eu-zurich-1"
  environment_code = "lab"
  stack_code       = "hub"
}

module "hub_network" {
  source           = "../../modules/hub_network"
  compartment_ocid = module.landing_zone.compartment_ids["network"]
  name_core        = module.naming.lab_name_core # zrh-lab-hub -> vcn-zrh-lab-hub-01
  onprem_cidrs     = ["192.0.2.0/24"]           # documentation range as placeholder
  freeform_tags    = { project = "acme-labs", managed = "terraform" }
}
```

The thin example stack is [envs/hub-network](../../envs/hub-network/README.md).

## Limits

- One region, one hub VCN, IPv4 only
- Lab VCNs attach directly to the DRG; traffic between them and on-premises uses the DRG default route tables.
  Routing through the hub VCN (e.g. a network appliance) needs own DRG and VCN route tables and is not part of the
  module
- NSG rules only for SSH and Oracle Net; other ports need own rules on the NSG OCIDs
- The Service Gateway takes the first service matching "All ... Services In Oracle Services Network"
