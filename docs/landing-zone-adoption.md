# Adopting existing resources into the landing zone modules

> **Untested:** the procedure below has not been run against a live tenancy yet. The module addresses and the
> `moved` syntax are checked with `terraform validate`, the legacy names with `terraform console`.

The modules `landing_zone`, `hub_network` and `site2site_vpn` keep the resource addresses of the former root
stacks (`terraform/envs/landing-zone`, `hub-network`, `site2site-vpn` up to version 0.7.1). A stack that already
manages these resources in its own state moves to the modules with `moved` blocks - no import, no rebuild.

**Acceptance condition:** `terraform plan` shows only `has moved to` lines and ends with
`No changes. Your infrastructure matches the configuration.` Anything else - an update in place, a replacement, a
destroy - means an input differs from the existing resource. Fix the input, never apply such a plan.

## Procedure

1. Back up the state: `terraform state pull > state-before-modules.json` (keep it private - it contains OCIDs and,
   for the VPN, the pre-shared key).
2. Replace the resource files of the stack with the module call. Pass exactly the values of the existing
   resources: names, descriptions, DNS labels, CIDRs, freeform tags (see [Legacy values](#legacy-values)).
3. Add a `moved.tf` with one block per resource (see [Resource addresses](#resource-addresses)).
4. `terraform init` (the module is new), then `terraform plan`. Read it in full, not only the summary line:
   `terraform plan -no-color | grep -E 'will be|must be|forces replacement'` must return nothing.
5. `terraform apply` - with no changes it only writes the new addresses into the state.
6. Keep the `moved` blocks until every copy of the state has been migrated; then they can go.

`prevent_destroy` on the root, security, network and labs compartments stays in the module. A plan that would
replace one of them fails with an error instead of showing a replacement - treat that as a wrong input, not as a
reason to remove the protection.

## Resource addresses

Inside each module the resources have the same address as in the former root module. The `moved` block only adds
the module prefix. Moving a whole resource also moves all its instances (`count`, `for_each`).

### landing_zone

| Former address | Module address |
| --- | --- |
| `oci_identity_compartment.root` (count) | `module.landing_zone.oci_identity_compartment.root` |
| `oci_identity_compartment.security` | `module.landing_zone.oci_identity_compartment.security` |
| `oci_identity_compartment.network` | `module.landing_zone.oci_identity_compartment.network` |
| `oci_identity_compartment.labs` | `module.landing_zone.oci_identity_compartment.labs` |
| `oci_identity_compartment.labs_compute` | `module.landing_zone.oci_identity_compartment.labs_compute` |
| `oci_identity_compartment.labs_database` | `module.landing_zone.oci_identity_compartment.labs_database` |
| `oci_identity_compartment.labs_sandbox` | `module.landing_zone.oci_identity_compartment.labs_sandbox` |
| `oci_identity_compartment.demo` | `module.landing_zone.oci_identity_compartment.demo` |
| `oci_identity_group.<key>` | `module.landing_zone.oci_identity_group.<key>` |
| `oci_identity_policy.<key>` | `module.landing_zone.oci_identity_policy.<key>` |
| `oci_identity_tag_namespace.oradba` | `module.landing_zone.oci_identity_tag_namespace.oradba` |
| `oci_identity_tag.<key>` | `module.landing_zone.oci_identity_tag.<key>` |

Group keys: `admins`, `network_admins`, `security_admins`, `labs_admins`, `readonly`. Policy keys: `admins`,
`network`, `labs`, `readonly`. Tag keys: `project`, `env`, `stack`, `owner`, `managed`.

### hub_network

| Former address | Module address |
| --- | --- |
| `oci_core_vcn.hub` | `module.hub_network.oci_core_vcn.hub` |
| `oci_core_internet_gateway.hub` | `module.hub_network.oci_core_internet_gateway.hub` |
| `oci_core_nat_gateway.hub` | `module.hub_network.oci_core_nat_gateway.hub` |
| `oci_core_service_gateway.hub` | `module.hub_network.oci_core_service_gateway.hub` |
| `oci_core_drg.hub` | `module.hub_network.oci_core_drg.hub` |
| `oci_core_drg_attachment.hub` | `module.hub_network.oci_core_drg_attachment.hub` |
| `oci_core_route_table.public` / `.private` | `module.hub_network.oci_core_route_table.public` / `.private` |
| `oci_core_network_security_group.bastion` / `.database` | `module.hub_network.oci_core_network_security_group.bastion` / `.database` |
| `oci_core_network_security_group_security_rule.bastion_ssh_onprem` (for_each, key = CIDR) | `module.hub_network.oci_core_network_security_group_security_rule.bastion_ssh_onprem` |
| `oci_core_network_security_group_security_rule.db_oracle_onprem` (for_each, key = CIDR) | `module.hub_network.oci_core_network_security_group_security_rule.db_oracle_onprem` |
| `oci_core_network_security_group_security_rule.bastion_egress` / `.db_egress` | `module.hub_network.oci_core_network_security_group_security_rule.bastion_egress` / `.db_egress` |
| `oci_core_subnet.public` / `.private` | `module.hub_network.oci_core_subnet.public` / `.private` |

### site2site_vpn

| Former address | Module address |
| --- | --- |
| `oci_core_cpe.onprem` | `module.site2site_vpn.oci_core_cpe.onprem` |
| `oci_core_ipsec.onprem` | `module.site2site_vpn.oci_core_ipsec.onprem` |
| `oci_core_ipsec_connection_tunnel_management.tunnel1` | `module.site2site_vpn.oci_core_ipsec_connection_tunnel_management.tunnel1` |
| `oci_core_ipsec_connection_tunnel_management.tunnel2` | `module.site2site_vpn.oci_core_ipsec_connection_tunnel_management.tunnel2` |

Data sources (`oci_core_services`, `oci_core_cpe_device_shapes`, `oci_core_ipsec_connection_tunnels`) are not in
the state as managed objects and need no `moved` block.

## Example moved.tf

```hcl
# landing zone stack
moved {
  from = oci_identity_compartment.root
  to   = module.landing_zone.oci_identity_compartment.root
}
moved {
  from = oci_identity_group.network_admins
  to   = module.landing_zone.oci_identity_group.network_admins
}
# ... one block per row of the table above

# hub network stack
moved {
  from = oci_core_network_security_group_security_rule.bastion_ssh_onprem
  to   = module.hub_network.oci_core_network_security_group_security_rule.bastion_ssh_onprem
}
```

### Other former addresses

A root stack with different resource names or with single rules instead of `for_each` moves the same way, one
block per resource, with the instance key on the module side:

```hcl
# a single SSH rule for one on-premises network becomes the for_each instance of its CIDR
moved {
  from = oci_core_network_security_group_security_rule.bastion_ssh_site
  to   = module.hub_network.oci_core_network_security_group_security_rule.bastion_ssh_onprem["192.0.2.0/24"]
}
# a CPE that was called differently in the old code
moved {
  from = oci_core_cpe.site
  to   = module.site2site_vpn.oci_core_cpe.onprem
}
```

Resources that were never in a Terraform state are adopted with `import` blocks (Terraform >= 1.5) on the module
address instead; the acceptance condition is the same.

## Legacy values

Every display name is an input. The defaults follow [namingconcept.md](namingconcept.md); existing resources keep
their names through the overrides below.

| Module | Input | Effect |
| --- | --- | --- |
| `landing_zone` | `org` | `cmp-<org>-...`, `grp-<org>-...`, `pol-<org>-...`, `tns-<org>-labs` |
| `landing_zone` | `names`, `descriptions` | Map, one key per resource; unknown keys fail the validation |
| `hub_network` | `name_core` | `vcn-<name_core>-01`, `sn-<name_core>-public-01`, ... |
| `hub_network` | `names` | Map, one key per resource |
| `hub_network` | `vcn_dns_label`, `public_subnet_dns_label`, `private_subnet_dns_label` | Must match - a different DNS label replaces the VCN or subnet |
| `site2site_vpn` | `name_core`, `site_name` | `cpe-<name_core>-<site_name>-01`, `ipsec-...-01`, `ipsec-...-t1`, `-t2` |
| `site2site_vpn` | `names` | Map with `cpe`, `ipsec`, `tunnel_1`, `tunnel_2` |
| `site2site_vpn` | `cpe_device_shape_id` | Pin the shape of the existing CPE (`terraform state show`) instead of the first shape OCI returns |

The former root stacks of this repository (up to 0.7.1) used the region code `chzh` and the organisation as name
segment. These inputs reproduce their names and descriptions:

```hcl
module "landing_zone" {
  source       = "../../modules/landing_zone"
  tenancy_ocid = var.tenancy_ocid
  org          = "oradba" # names were already {resource}-{org}-{purpose}

  freeform_tags = { project = "oradba-labs", owner = var.owner, env = "landing-zone", managed = "terraform" }

  descriptions = {
    compartment_root          = "OraDBA Labs - Enclosing compartment"
    compartment_security      = "OraDBA Labs - Security: IAM, Vault, Secrets, Audit"
    compartment_network       = "OraDBA Labs - Network: VCN, DRG, IPSec, Gateways"
    compartment_labs          = "OraDBA Labs - Lab workloads parent"
    compartment_labs_compute  = "OraDBA Labs - Compute instances"
    compartment_labs_database = "OraDBA Labs - ADB, DB Systems, Data Safe"
    compartment_labs_sandbox  = "OraDBA Labs - Temporary / throwaway resources"
    compartment_demo          = "OraDBA Labs - Demo resources for presentations"
    group_admins              = "OraDBA tenant administrators (break-glass)"
    group_network_admins      = "OraDBA network compartment administrators"
    group_security_admins     = "OraDBA security compartment administrators"
    group_labs_admins         = "OraDBA labs compartment administrators"
    group_readonly            = "OraDBA read-only access"
    policy_admins             = "OraDBA admin group policies"
    policy_network            = "OraDBA network admin policies"
    policy_labs               = "OraDBA labs admin policies"
    policy_readonly           = "OraDBA read-only policies"
    tag_namespace             = "OraDBA Labs tag namespace"
    tag_env                   = "Environment: l, ws, d, t, p"
  }
}

module "hub_network" {
  source           = "../../modules/hub_network"
  compartment_ocid = var.network_compartment_id
  name_core        = "chzh-oradba-hub" # vcn-chzh-oradba-hub-01, sn-chzh-oradba-hub-public-01, ...
  vcn_dns_label    = "oradba"
  onprem_cidrs     = var.onprem_cidrs
  freeform_tags    = { project = "oradba-labs", owner = var.owner, env = "landing-zone", managed = "terraform" }
}

module "site2site_vpn" {
  source           = "../../modules/site2site_vpn"
  compartment_ocid = var.network_compartment_id
  drg_id           = module.hub_network.drg_id
  name_core        = "chzh-oradba" # cpe-chzh-oradba-onprem-01, ipsec-chzh-oradba-onprem-t1, ...
  site_name        = "onprem"
  cpe_ip_address   = var.cpe_ip_address
  onprem_cidrs     = var.onprem_cidrs
  shared_secret    = var.shared_secret # same key as before, from TF_VAR_shared_secret
  freeform_tags    = { project = "oradba-labs", owner = var.owner, env = "landing-zone", managed = "terraform" }
}
```

If single names differ from the pattern, set them per key, e.g. `names = { vcn = "<existing VCN name>" }`.

## Pitfalls

| Symptom in the plan | Cause | Fix |
| --- | --- | --- |
| `dns_label` forces replacement | DNS label input differs from the existing VCN or subnet | Set `vcn_dns_label` / `*_subnet_dns_label` to the existing value |
| `statements` updated in place | A group name or compartment OCID differs | Override the group names, check the compartment `moved` blocks |
| `freeform_tags` updated in place | Tag map differs | Pass exactly the existing map |
| `description` updated in place | Description differs | Override via `descriptions` |
| `cpe_device_shape_id` forces replacement | OCI returned the shapes in another order | Set `cpe_device_shape_id` from the state |
| `shared_secret` updated in place | Different pre-shared key in `TF_VAR_shared_secret` | Use the key that is configured on the router |
| `Error: Instance cannot be destroyed` | A protected compartment would be replaced | Wrong `moved` target or name - fix the input |
