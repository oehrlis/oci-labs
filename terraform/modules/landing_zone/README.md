# Landing zone module

> **Untested:** no `terraform apply` of this module is documented yet. `terraform validate` passes.

Foundation of a lab tenancy in one region: compartment hierarchy, IAM groups and policies, a tag namespace with
five tag keys. Names follow the landing zone pattern `{resource}-{org}-{purpose}` of
[docs/namingconcept.md](../../../docs/namingconcept.md); every name and description can be overridden to adopt
existing resources ([docs/landing-zone-adoption.md](../../../docs/landing-zone-adoption.md)).

## What gets created

| Resource | Default name | Address in the module |
| --- | --- | --- |
| Enclosing compartment (optional) | `cmp-<org>-root` | `oci_identity_compartment.root[0]` |
| Compartments | `cmp-<org>-security`, `-network`, `-labs`, `-demo` | `oci_identity_compartment.security`, `.network`, `.labs`, `.demo` |
| Sub-compartments of labs | `cmp-<org>-labs-compute`, `-labs-database`, `-labs-sandbox` | `oci_identity_compartment.labs_compute`, `.labs_database`, `.labs_sandbox` |
| Groups | `grp-<org>-admins`, `-network-admins`, `-security-admins`, `-labs-admins`, `-readonly` | `oci_identity_group.admins`, `.network_admins`, `.security_admins`, `.labs_admins`, `.readonly` |
| Policies | `pol-<org>-admins`, `-network`, `-labs`, `-readonly` | `oci_identity_policy.admins`, `.network`, `.labs`, `.readonly` |
| Tag namespace | `tns-<org>-labs` | `oci_identity_tag_namespace.oradba` |
| Tag keys | `project`, `env`, `stack`, `owner`, `managed` | `oci_identity_tag.<key>` |

Root, security, network and labs compartments carry `prevent_destroy`. Groups, policies and the tag namespace live
in the tenancy root compartment. Group membership is not managed here.

Policy statements:

| Policy | Statements |
| --- | --- |
| admins | manage all-resources in tenancy |
| network | manage virtual-network-family, drgs, ipsec-connections, cpes in the network compartment; read all-resources |
| labs | manage all-resources in labs and demo; use virtual-network-family in network; read all-resources |
| readonly | read all-resources in tenancy |

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `tenancy_ocid` | string | - | Tenancy OCID |
| `org` | string | - | Organisation code, lowercase alphanumeric, 2-16 characters |
| `create_enclosing_compartment` | bool | `true` | `false` puts the compartments directly below the tenancy root |
| `freeform_tags` | map(string) | `{}` | Tags on every compartment, group, policy and the namespace |
| `names` | map(string) | `{}` | Name overrides, keys below; unknown keys fail the validation |
| `descriptions` | map(string) | `{}` | Description overrides, keys of `names` plus `tag_project`, `tag_env`, `tag_stack`, `tag_owner`, `tag_managed` |

Keys of `names`: `compartment_root`, `compartment_security`, `compartment_network`, `compartment_labs`,
`compartment_labs_compute`, `compartment_labs_database`, `compartment_labs_sandbox`, `compartment_demo`,
`group_admins`, `group_network_admins`, `group_security_admins`, `group_labs_admins`, `group_readonly`,
`policy_admins`, `policy_network`, `policy_labs`, `policy_readonly`, `tag_namespace`.

## Outputs

| Name | Description |
| --- | --- |
| `compartment_ids` | Map `root`, `security`, `network`, `labs`, `labs_compute`, `labs_database`, `labs_sandbox`, `demo` -> OCID; `root` is the tenancy OCID without enclosing compartment |
| `group_ids` | Map of the five group keys -> OCID |
| `tag_namespace_id` | OCID of the tag namespace |
| `names` | Effective display names (defaults merged with the overrides) |

## Example

```hcl
module "landing_zone" {
  source = "../../modules/landing_zone"

  tenancy_ocid = var.tenancy_ocid
  org          = "acme"

  freeform_tags = {
    project = "acme-labs"
    owner   = "owner@example.com"
    managed = "terraform"
  }

  # only where an existing resource carries another name
  names = {
    compartment_labs_sandbox = "cmp-acme-scratch"
  }
}
```

A misspelt key (`compartment_sandbox`) stops `terraform validate` with `names: unknown key`. The thin example stack
is [envs/landing-zone](../../envs/landing-zone/README.md).

## Limits

- Policy statements name the groups (`Allow group grp-...`). In an identity-domain tenancy this resolves to the
  `Default` domain; groups of another domain need `'<domain>'/'<group>'` - not supported by this module
- Compartments are created without `enable_delete`: the OCI provider then takes over an existing compartment of the
  same name instead of failing, and `terraform destroy` only removes it from the state - the compartment stays in
  the tenancy. `prevent_destroy` on root, security, network and labs additionally stops a plan that would replace
  them
- Removing the tag namespace is slow (OCI retires it first and deletes it in the background)
