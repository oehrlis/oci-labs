# OCI Resource Naming Concept - OraDBA Labs

This document is the one naming reference for every OCI resource in this repository: the landing zone foundation
(compartments, IAM, tag namespace), the shared hub network and the Site-to-Site VPN, and the lab workloads. The
Terraform implementation is the [naming module](../terraform/modules/naming/README.md); the landing zone modules
take every display name as an input, so existing resources keep their names (see [Legacy names](#legacy-names)).

## Goals

- Consistent, unambiguous names for all OCI resources
- Easy filtering, search and cleanup in the console, CLI, API and Terraform
- Fully automated deployments (Terraform, Resource Manager, CI/CD) without hand-made names
- Region, environment, stack, component and instance visible in the name
- Aligned with the OCI Core Landing Zone and the CIS OCI Foundations Benchmark
- Existing resources are never renamed just to follow the scheme

## Two patterns

### Workload resources

Compute, network, database, storage and every other resource that belongs to a lab, a workshop or the hub:

```text
{resource}-{region}-{env}-{stack}-{component}-{nn}
```

Optionally with a qualifier before the number:

```text
{resource}-{region}-{env}-{stack}-{component}-{additional}-{nn}
```

Examples: `vcn-zrh-lab-cpu-net-01`, `sn-zrh-lab-cpu-db-01`, `ci-zrh-lab-cpu-db-01`, `bkt-zrh-lab-cpu-stage-01`.

### Landing zone resources

Tenancy-wide resources that exist once per organisation and have no region or environment:

```text
{resource}-{org}-{purpose}
```

Used for compartments (`cmp`), IAM groups (`grp`), IAM policies (`pol`) and tag namespaces (`tns`):
`cmp-oradba-network`, `grp-oradba-network-admins`, `pol-oradba-network`, `tns-oradba-labs`.

## Field definitions

### Workload fields

| Field | Description | Values |
| --- | --- | --- |
| `resource` | Resource type code | `ci`, `vcn`, `sn`, `bkt`, ... ([Resource codes](#resource-codes)) |
| `region` | Official OCI region key, lower case | `zrh`, `fra`, `iad`, `lhr` ([Region codes](#region-codes)) |
| `env` | Environment code | `lab`, `ws`, `dev`, `test`, `prod` ([Environment codes](#environment-codes)) |
| `stack` | Lab, workshop or project type; lowercase alphanumeric, no hyphens, 2-16 characters | `cpu`, `odb19eng`, `hub` ([Stack codes](#stack-codes)) |
| `component` | Function or role within the stack | `gw`, `db`, `net`, `public` ([Component codes](#component-codes)) |
| `additional` | Optional qualifier | `sec`, `ro`, `ha`, `data` |
| `nn` | Two-digit running number of the resource | `01`, `02` |

The pattern has one number field - the resource's own. A second lab of the same kind gets its own stack code
(`cpu`, `cpu2`), not a second number.

### Landing zone fields

| Field | Description | Values |
| --- | --- | --- |
| `resource` | `cmp`, `grp`, `pol` or `tns` | |
| `org` | Organisation code; lowercase alphanumeric, 2-16 characters | `oradba` |
| `purpose` | Function; may contain hyphens for nested compartments and roles | `root`, `network`, `labs-compute`, `network-admins` |

## General rules

- Lower case only, hyphens as separator - no underscores, no dots
- At most 63 characters per name (also for resources that allow more)
- Number fields are two digits, zero-padded (`01`, not `1`)
- DNS labels (VCN, subnet) are separate from the display name: 1-15 alphanumeric characters starting with a
  letter, and they cannot change without replacing the resource
- Terraform identifiers use underscores, display names hyphens:
  `resource "oci_core_vcn" "hub"` with `display_name = "vcn-zrh-lab-hub-01"`

## Resource codes

The codes are also available as the `resource_codes` output of the naming module.

### Identity and governance

| Resource | Code | Pattern |
| --- | --- | --- |
| Compartment | `cmp` | landing zone |
| IAM group | `grp` | landing zone |
| IAM policy | `pol` | landing zone |
| Tag namespace | `tns` | landing zone |
| Dynamic group | `dg` | workload |
| Identity domain user | `usr` | workload |
| Identity domain application | `app` | workload |

### Network

| Resource | Code |
| --- | --- |
| VCN | `vcn` |
| Subnet | `sn` |
| Route table | `rtb` |
| Security list | `sl` |
| Network security group | `nsg` |
| Internet gateway | `igw` |
| NAT gateway | `ngw` |
| Service gateway | `sgw` |
| Dynamic routing gateway | `drg` |
| DRG attachment | `drga` |
| Customer premises equipment | `cpe` |
| IPSec connection and tunnels | `ipsec` |
| Load balancer | `lb` |

### Compute, storage, database and operations

| Resource | Code |
| --- | --- |
| Compute instance | `ci` |
| Block volume | `bv` |
| Volume attachment | `va` |
| Object storage bucket | `bkt` |
| Autonomous Database | `adb` |
| DB system | `dbs` |
| Vault | `vlt` |
| Key | `key` |
| Secret | `sec` |
| Log group | `lg` |
| Log | `log` |
| Resource scheduler schedule | `sched` |

## Region codes

The region field is the official OCI region key in lower case. The naming module maps the region name to the key
(`region_key = "eu-zurich-1"` -> `zrh`) or accepts the key directly.

| OCI region | Code |
| --- | --- |
| `eu-zurich-1` | `zrh` |
| `eu-frankfurt-1` | `fra` |
| `us-ashburn-1` | `iad` |
| `uk-london-1` | `lhr` |

A new region is added to `region_codes` in `terraform/modules/naming/main.tf` and to the `region_key` validation in
`variables.tf`.

## Environment codes

| Environment | Code | Legacy code |
| --- | --- | --- |
| Lab | `lab` | `l` |
| Workshop | `ws` | `ws` |
| Development | `dev` | `d` |
| Test | `test` | `t` |
| Production | `prod` | `p` |

The naming module exposes the mapping as `environment_codes`.

## Stack codes

| Lab or project type | Stack code |
| --- | --- |
| Shared hub network and Site-to-Site VPN | `hub` |
| CPU patch test lab | `cpu` |
| Oracle DB 19c engineering | `odb19eng` |
| Oracle DB 21c engineering | `odb21eng` |
| Oracle DB 26ai engineering | `odb26ai` |
| Oracle DB security labs | `odbsec` |
| Oracle OUD / audit engineering | `odbaud` |
| Oracle WebLogic engineering | `odbwls` |
| Autonomous Database labs | `odbadb` |
| Data Safe labs | `odbds` |
| Windows AD / CMU / Kerberos | `windc` |
| IAM / MFA OMA setup | `mfaoma` |
| General / sandbox | `common` |

## Component codes

| Component | Code |
| --- | --- |
| Network (VCN of a lab) | `net` |
| Public / private / DB / app subnet | `public`, `private`, `db`, `app` |
| Jumphost / gateway | `gw` |
| Bastion | `bastion` |
| DB host | `db` |
| Primary / standby DB host | `pri`, `stb` |
| Windows domain controller | `dc` |
| OUD host | `oud` |
| WebLogic server | `wls` |
| Monitoring / tools | `mon` |
| WireGuard (if separate) | `wg` |
| On-premises site of a VPN | `onprem` |

## Landing zone

### Compartments

```text
Root tenancy
├── cmp-<org>-root                  # enclosing compartment
│   ├── cmp-<org>-security          # IAM, Vault, Secrets, Audit
│   ├── cmp-<org>-network           # VCN, DRG, IPSec, gateways
│   ├── cmp-<org>-labs              # lab workloads (parent)
│   │   ├── cmp-<org>-labs-compute  # compute instances
│   │   ├── cmp-<org>-labs-database # ADB, DB systems, Data Safe
│   │   └── cmp-<org>-labs-sandbox  # temporary / throwaway resources
│   └── cmp-<org>-demo              # demo resources for presentations
└── ManagedCompartmentForPaaS       # OCI-managed, do not touch
```

### IAM and tags

```text
grp-<org>-admins            # tenant administrators (break-glass)
grp-<org>-network-admins    # network compartment administrators
grp-<org>-security-admins   # security compartment administrators
grp-<org>-labs-admins       # labs and demo compartment administrators
grp-<org>-readonly          # read-only across the tenancy

pol-<org>-admins            # full access for the admin group
pol-<org>-network           # network family, DRGs, IPSec, CPEs in the network compartment
pol-<org>-labs              # labs and demo, use of the network compartment
pol-<org>-readonly          # read all resources

tns-<org>-labs              # tag namespace with project, env, stack, owner, managed
```

### Hub network and Site-to-Site VPN

The hub is a workload with stack code `hub`. The VCN, gateways and DRG exist once per hub and carry no component
field; subnets, route tables, NSGs and the VPN objects name their role.

```text
vcn-zrh-lab-hub-01               # hub VCN
igw-zrh-lab-hub-01               # internet gateway
ngw-zrh-lab-hub-01               # NAT gateway
sgw-zrh-lab-hub-01               # service gateway
drg-zrh-lab-hub-01               # dynamic routing gateway
drga-zrh-lab-hub-01              # DRG attachment of the hub VCN
rtb-zrh-lab-hub-public-01        # route table public
rtb-zrh-lab-hub-private-01       # route table private
nsg-zrh-lab-hub-bastion-01       # NSG bastion (SSH from on-premises)
nsg-zrh-lab-hub-db-01            # NSG database (Oracle Net from on-premises)
sn-zrh-lab-hub-public-01         # public subnet
sn-zrh-lab-hub-private-01        # private subnet
cpe-zrh-lab-hub-onprem-01        # on-premises IPSec router
ipsec-zrh-lab-hub-onprem-01      # IPSec connection
ipsec-zrh-lab-hub-onprem-t1      # tunnel 1 (t2: tunnel 2)
```

## Workload examples

```text
vcn-zrh-lab-cpu-net-01           # lab VCN
sn-zrh-lab-cpu-db-01             # DB subnet
ci-zrh-lab-cpu-gw-01             # jumphost
ci-zrh-lab-cpu-db-01             # DB host
bv-zrh-lab-cpu-db-data-01        # additional data volume of the DB host
ci-zrh-ws-odb19eng-db-01         # workshop DB host 1
ci-zrh-ws-odb19eng-db-02         # workshop DB host 2
adb-fra-dev-odbadb-core-01       # ADB in Frankfurt, development
bkt-zrh-lab-cpu-stage-01         # staging bucket
```

## Tagging

Names identify, tags classify. Every resource carries the freeform tags below; with a tag namespace the same keys
are also defined tags (`tns-<org>-labs.project`, ...).

```hcl
freeform_tags = {
  project = "oradba-labs"
  env     = "lab"       # environment code
  stack   = "cpu"       # stack code
  owner   = "owner@example.com"
  managed = "terraform"
}
```

The naming module adds `stack`, `env`, `region` and `lab_idx` to `common_freeform_tags` (`base_freeform_tags`).

## Terraform integration

New stacks use the naming module with `name_scheme = "oci"`; resources append component and number to
`lab_name_core`:

```hcl
module "naming" {
  source           = "../../modules/naming"
  name_scheme      = "oci"
  region_key       = var.region # eu-zurich-1 -> zrh
  environment_code = "lab"
  stack_code       = "cpu"
}

resource "oci_core_subnet" "db" {
  display_name = "${module.naming.resource_codes.subnet}-${module.naming.lab_name_core}-db-01" # sn-zrh-lab-cpu-db-01
  # ...
}
```

The landing zone modules build their default names from `org` (`landing_zone`) or a `name_core`
(`hub_network`, `site2site_vpn`, e.g. `module.naming.lab_name_core` = `zrh-lab-hub`) and take every display name as
an override (`names` map).

## Legacy names

Existing resources keep their names. Renaming a resource only to follow this concept is not worth the risk: DNS
labels and some names cannot change in place, and scripts, runbooks and policies refer to the names. The naming
module keeps `name_scheme = "legacy"` as default for that reason, the landing zone modules take the old names as
overrides.

### Field mapping

| Field | Legacy value | Current value |
| --- | --- | --- |
| Region `eu-zurich-1` | `chzh` | `zrh` |
| Region `eu-frankfurt-1` | `eu-frn` | `fra` |
| Region `us-ashburn-1` | `us-ash` | `iad` |
| Region `uk-london-1` | `uk-lon` | `lhr` |
| Environment | `l`, `ws`, `d`, `t`, `p` | `lab`, `ws`, `dev`, `test`, `prod` |
| Lab instance | in the name core: `chzh-l-odb19eng-01-...` | no field; own stack code per lab |
| Hub and VPN name core | `<region>-<org>` + `hub`: `chzh-oradba-hub` | `<region>-<env>-hub`: `zrh-lab-hub` |
| Landing zone | `{resource}-{org}-{purpose}` | unchanged |

### Name mapping

| Resource | Legacy name | Current scheme |
| --- | --- | --- |
| Lab VCN (`core`, `cpu-patch-*`, `ad-cmu-test`) | `vcn-chzh-l-<stack>-01-net-01` | `vcn-zrh-lab-<stack>-net-01` |
| Lab DB host | `ci-chzh-l-<stack>-01-db-01` | `ci-zrh-lab-<stack>-db-01` |
| Hub VCN | `vcn-chzh-oradba-hub-01` | `vcn-zrh-lab-hub-01` |
| Hub subnet | `sn-chzh-oradba-hub-public-01` | `sn-zrh-lab-hub-public-01` |
| Hub NSG | `nsg-chzh-oradba-hub-db-01` | `nsg-zrh-lab-hub-db-01` |
| CPE | `cpe-chzh-oradba-<site>-01` | `cpe-zrh-lab-hub-<site>-01` |
| IPSec connection / tunnel | `ipsec-chzh-oradba-<site>-01` / `-t1` | `ipsec-zrh-lab-hub-<site>-01` / `-t1` |
| Compartment, group, policy, tag namespace | `cmp-oradba-network`, ... | unchanged |

### Which stack uses which scheme

| Stack | Scheme |
| --- | --- |
| `envs/core`, `envs/cpu-patch-test`, `envs/cpu-patch-26ai`, `envs/cpu-patch-wls`, `envs/ad-cmu-test` | legacy (`region_key = "chzh"`, `environment_code = "l"`) |
| `envs/datasafe-demo` | legacy scheme with current values (`zrh`, `lab`) |
| `templates/core`, `envs/hub-network`, `envs/site2site-vpn` | oci |
| `envs/landing-zone` | landing zone pattern |

Adopting a deployed landing zone, hub or VPN with its old names into the modules:
[landing-zone-adoption.md](landing-zone-adoption.md).

## References

- [OCI regions and region keys](https://docs.oracle.com/en-us/iaas/Content/General/Concepts/regions.htm)
- [OCI resource naming guidelines](https://docs.oracle.com/en/cloud/foundation/cloud_architecture/governance/naming.html)
- [OCI Core Landing Zone](https://docs.oracle.com/en-us/iaas/Content/cloud-adoption-framework/oci-core-landing-zone.htm)
- [OCI Landing Zones on GitHub](https://github.com/oci-landing-zones)
- [CIS OCI Foundations Benchmark](https://www.cisecurity.org/benchmark/oracle_cloud)
- [Azure resource naming recommendations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
