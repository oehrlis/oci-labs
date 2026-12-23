# OCI Landing Zone

> **Untested:** the modules and example stacks pass `terraform validate`; no `terraform apply` from this repository
> is documented yet. Treat the flow below as the intended procedure until a run confirms it.

Simplified landing zone for a single lab tenancy in one region: compartment hierarchy, IAM groups and policies, tag
namespace, hub network and an optional Site-to-Site VPN to an on-premises network. The logic lives in three
modules, the example stacks in `terraform/envs/` only call them:

| Order | Module | Example stack | Creates |
| --- | --- | --- | --- |
| 1 | [landing_zone](../terraform/modules/landing_zone/README.md) | `terraform/envs/landing-zone` | Compartments, IAM groups and policies, tag namespace |
| 2 | [hub_network](../terraform/modules/hub_network/README.md) | `terraform/envs/hub-network` | Hub VCN, gateways, DRG, route tables, NSGs, subnets |
| 3 | [site2site_vpn](../terraform/modules/site2site_vpn/README.md) | `terraform/envs/site2site-vpn` | CPE, IPSec connection, two tunnels |

Names follow [namingconcept.md](namingconcept.md). Existing deployments move into the modules without a rebuild:
[landing-zone-adoption.md](landing-zone-adoption.md). The lab stacks (`envs/core`, `envs/cpu-patch-test`, ...)
are independent of these three; they can attach their VCN to the hub DRG.

```text
On-premises network (onprem_cidrs, e.g. 192.0.2.0/24)
    <-> IPSec IKEv2, two tunnels, static routing
DRG  drg-zrh-lab-hub-01                        cmp-<org>-network
    ├── Hub VCN   vcn-zrh-lab-hub-01  10.0.0.0/16
    │     ├── sn-zrh-lab-hub-public-01   10.0.0.0/24  IGW, NSG bastion
    │     └── sn-zrh-lab-hub-private-01  10.0.1.0/24  NAT + Service GW, NSG database
    └── Lab VCNs  (network module, drg_id)  10.19.0.0/16 ...
```

## From an empty tenancy to the tunnel

### Prerequisites

- An OCI tenancy and a user in the Administrators group with an API key (`~/.oci/config`)
- Terraform >= 1.9, the OCI CLI for the checks, a secret store for the pre-shared key (examples use `op`)
- An on-premises IPSec router with a fixed public IPv4 address
- An address plan without overlaps: hub VCN, lab VCNs and every on-premises network must be disjoint

The sections below run in this order:

1. [Landing zone](#landing-zone) - compartments, groups, policies, tags
2. [Hub network](#hub-network) - VCN, gateways, DRG, subnets, NSGs
3. [Site-to-Site VPN](#site-to-site-vpn) - CPE, IPSec connection, two tunnels
4. [On-premises router](#on-premises-router) - the other end of both tunnels
5. [Check the tunnels](#check-the-tunnels) - both tunnels UP, database and SSH reachable
6. [Lab VCNs](#lab-vcns) - attach lab stacks to the hub DRG

### Landing zone

```bash
cd terraform/envs/landing-zone
cp terraform.tfvars.example terraform.tfvars    # git-ignored: tenancy, user, key, region, org, owner
terraform init
terraform plan                                   # 8 compartments, 5 groups, 4 policies, namespace + 5 tags
terraform apply
terraform output compartment_ids                 # "network" is the input of the next two stacks
```

Then assign users to the groups in the console (Identity - Domains - Users). Terraform does not manage
membership, and the OCI defaults (`Administrators`, `Tenant Admin Policy`) stay untouched.

### Hub network

```bash
cd ../hub-network
cp terraform.tfvars.example terraform.tfvars    # network_compartment_id, CIDRs, onprem_cidrs
terraform init
terraform plan                                   # VCN, 3 gateways, DRG + attachment, 2 route tables, 2 NSGs + rules, 2 subnets
terraform apply
terraform output drg_id
```

With `onprem_cidrs = []` no route to on-premises and no NSG ingress exists; set the real on-premises networks
before the Site-to-Site VPN step or together with it.

### Site-to-Site VPN

```bash
cd ../site2site-vpn
cp terraform.tfvars.example terraform.tfvars    # network_compartment_id, drg_id, cpe_ip_address, onprem_cidrs, oci_cidrs
export TF_VAR_shared_secret="$(op read "op://<vault>/<item>/password")"
terraform init
terraform plan                                   # CPE, IPSec connection, 2 tunnel configurations
terraform apply
terraform output router_config                   # peers, local and remote networks
```

### On-premises router

Configure two route-based IPSec tunnels to the two peers of `router_config` with the same pre-shared key, IKEv2 and
the parameters in [site2site-vpn.md](site2site-vpn.md#tunnel-parameters). Local networks are `onprem_cidrs`,
remote networks `oci_cidrs` (hub VCN plus every lab VCN that should be reachable).

### Check the tunnels

```bash
oci network ip-sec-tunnel list --ipsc-id "$(terraform output -raw ipsec_id)" \
  --query 'data[*].{ip:"vpn-ip",status:status}' --output table   # both tunnels UP
```

A host in the private hub subnet with the database NSG answers on 1521 from an on-premises address; SSH to a host
with the bastion NSG works from on-premises. Troubleshooting: [site2site-vpn.md](site2site-vpn.md#troubleshooting).

### Lab VCNs

A lab stack attaches its VCN to the hub DRG through the [network module](../terraform/modules/network/README.md)
(`drg_id`, `home_cidrs` = on-premises networks). Add the lab CIDR to `oci_cidrs` and to the remote networks of the
router.

### State

Each stack has its own state. The first apply can run with local state; for shared use move the state into an OCI
Object Storage bucket (S3-compatible backend, one key per stack, `terraform init -migrate-state`). The VPN state
contains the pre-shared key in clear text - the bucket must be private and encrypted.

### Teardown

Reverse order: VPN, hub network, landing zone. Compartments are not deleted by `terraform destroy` (no
`enable_delete`), they stay in the tenancy; root, security, network and labs additionally carry
`prevent_destroy`, so a destroy of the landing zone stack stops with an error until that is removed on purpose.

## Costs

At the time of writing OCI charges nothing for compartments, IAM, tags, VCNs, subnets, route tables, NSGs, the
Internet, NAT and Service Gateway, the DRG and Site-to-Site VPN connections. What costs money is the traffic and
what runs inside: outbound data transfer above the monthly free allowance, compute instances, block volumes and
databases of the labs. Check the current [OCI price list](https://www.oracle.com/cloud/price-list/) before relying
on this - prices and free allowances change.

## Limits

| Area | Limit |
| --- | --- |
| Scope | One tenancy, one region, one hub VCN, IPv4 only |
| Status | Untested until an apply is documented; adoption checked only with `validate` and `console` |
| IAM | Policies name groups of the `Default` identity domain; group membership is manual |
| IAM | Broad policies for a lab: labs admins manage all resources in labs and demo, everybody in a group reads the tenancy |
| Security baseline | No Cloud Guard, Vault, budgets, audit retention, flow logs or notifications - not a CIS-complete landing zone |
| VPN | Static routing, no BGP; one CPE; fixed public IPv4 of the router required |
| VPN | Pre-shared key in the Terraform state |
| Network | NSG rules only for SSH and Oracle Net from on-premises; routing through the hub VCN (appliance) not covered |

### Free Tier

| Feature | Status | Workaround |
| --- | --- | --- |
| ADB private endpoint | not available | Public endpoint with IP allowlist |
| Compute shapes | limited | Flex shapes (E4/A1) |
| Always Free ADB | 2 instances | More via credits |
