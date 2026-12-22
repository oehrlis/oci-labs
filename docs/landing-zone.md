# OCI Landing Zone

Simplified landing zone for a single lab tenant in one region: compartment hierarchy, IAM groups and policies,
tag namespace, hub network and an optional Site2Site VPN. The Terraform stacks live in `terraform/envs/`, the
resource naming scheme is in [namingconcept.md](namingconcept.md).

## Stacks and deployment order

| Order | Stack | Creates |
| --- | --- | --- |
| 1 | `terraform/envs/landing-zone` | Compartments, IAM groups and policies, tag namespace |
| 2 | `terraform/envs/hub-network` | Hub VCN, gateways, DRG, route tables, NSGs, subnets |
| 3 | `terraform/envs/site2site-vpn` | CPE and IPSec connection (optional, see [site2site-vpn.md](site2site-vpn.md)) |

Each stack has its own state. The outputs of one stack are inputs of the next (`compartment_ids`, `drg_id`):

```bash
cd terraform/envs/landing-zone && terraform init && terraform apply
terraform output compartment_ids      # network compartment OCID for hub-network
cd ../hub-network && terraform init && terraform apply
terraform output drg_id               # DRG OCID for site2site-vpn
```

For shared use put the state into an OCI Object Storage backend (S3-compatible, one key per stack) instead of
local files. The lab stacks themselves (`envs/core`, `envs/cpu-patch-test`, ...) are independent of these three.

## Compartment structure

```text
Root tenancy
├── cmp-<org>-root                  # Enclosing compartment
│   ├── cmp-<org>-security          # IAM, Vault, Secrets, Audit
│   ├── cmp-<org>-network           # VCN, DRG, IPSec, Gateways
│   ├── cmp-<org>-labs              # Lab workloads (parent)
│   │   ├── cmp-<org>-labs-compute  # Compute instances
│   │   ├── cmp-<org>-labs-database # ADB, DB systems, Data Safe
│   │   └── cmp-<org>-labs-sandbox  # Temporary / throwaway resources
│   └── cmp-<org>-demo              # Demo resources for presentations
└── ManagedCompartmentForPaaS       # OCI-managed, do not touch
```

`<org>` is the `org` variable (default `oradba`). With `create_enclosing_compartment = false` the sub-compartments
sit directly below the tenancy root. The compartments `security`, `network`, `labs` and the root carry
`prevent_destroy`.

## IAM

| Group | Purpose |
| --- | --- |
| `grp-<org>-admins` | Tenant administrators (break-glass) |
| `grp-<org>-network-admins` | Network compartment administrators |
| `grp-<org>-security-admins` | Security compartment administrators |
| `grp-<org>-labs-admins` | Labs and demo compartment administrators |
| `grp-<org>-readonly` | Read-only across the tenancy |

| Policy | Purpose |
| --- | --- |
| `pol-<org>-admins` | Full access for the admin group |
| `pol-<org>-network` | Network family, DRGs, IPSec, CPEs in the network compartment |
| `pol-<org>-labs` | Full access in labs and demo, `use virtual-network-family` in network |
| `pol-<org>-readonly` | Read all resources |

Keep the OCI defaults (`Administrators`, `Tenant Admin Policy`) and never touch the OCI-managed policies. In an
identity-domain tenancy with federated users, group membership is assigned in the console (Identity - Domains -
Users), not by Terraform.

## Network

| Resource | Name |
| --- | --- |
| VCN | `vcn-<region>-<org>-hub-01` |
| DRG | `drg-<region>-<org>-hub-01` |
| Public subnet (`10.0.0.0/24`) | `sn-<region>-<org>-hub-public-01` |
| Private subnet (`10.0.1.0/24`) | `sn-<region>-<org>-hub-private-01` |
| NSG bastion / database | `nsg-<region>-<org>-hub-bastion-01` / `nsg-<region>-<org>-hub-db-01` |

On-premises networks listed in `onprem_cidrs` are routed via the DRG from both route tables and are the only
ingress sources of the two NSGs (SSH 22, Oracle Net 1521-1522).

## Known limits (Free Tier)

| Feature | Status | Workaround |
| --- | --- | --- |
| ADB private endpoint | not available | Public endpoint with IP allowlist |
| Compute shapes | limited | Flex shapes (E4/A1) |
| Always Free ADB | 2 instances | More via credits |

## Naming

Landing zone resources follow `{resource}-{org}-{purpose}` (`cmp-oradba-network`, `grp-oradba-network-admins`,
`pol-oradba-network`); workload resources follow the scheme in [namingconcept.md](namingconcept.md).
