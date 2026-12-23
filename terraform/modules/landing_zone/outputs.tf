# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Outputs of the landing_zone module: compartment, group and tag
#              namespace OCIDs plus the effective display names.
# Notes......: Keys of compartment_ids and group_ids match the former
#              terraform/envs/landing-zone outputs.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "compartment_ids" {
  description = "Map of compartment keys to OCIDs; root is the tenancy OCID when create_enclosing_compartment = false."
  value = {
    root          = local.parent_compartment_id
    security      = oci_identity_compartment.security.id
    network       = oci_identity_compartment.network.id
    labs          = oci_identity_compartment.labs.id
    labs_compute  = oci_identity_compartment.labs_compute.id
    labs_database = oci_identity_compartment.labs_database.id
    labs_sandbox  = oci_identity_compartment.labs_sandbox.id
    demo          = oci_identity_compartment.demo.id
  }
}

output "group_ids" {
  description = "Map of group keys to OCIDs."
  value = {
    admins          = oci_identity_group.admins.id
    network_admins  = oci_identity_group.network_admins.id
    security_admins = oci_identity_group.security_admins.id
    labs_admins     = oci_identity_group.labs_admins.id
    readonly        = oci_identity_group.readonly.id
  }
}

output "tag_namespace_id" {
  description = "OCID of the tag namespace."
  value       = oci_identity_tag_namespace.oradba.id
}

output "names" {
  description = "Effective display names (defaults merged with the overrides), keyed like the names input."
  value       = local.name
}

# --- EOF ----------------------------------------------------------------------
