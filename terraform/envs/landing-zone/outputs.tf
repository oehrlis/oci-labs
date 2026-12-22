# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Outputs: compartment OCIDs, IAM group IDs and tag namespace ID
#              for consumption by downstream stacks (network, vpn).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "compartment_ids" {
  description = "Map of compartment names to OCIDs"
  value = {
    root          = var.create_enclosing_compartment ? oci_identity_compartment.root[0].id : var.tenancy_ocid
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
  description = "Map of group names to OCIDs"
  value = {
    admins          = oci_identity_group.admins.id
    network_admins  = oci_identity_group.network_admins.id
    security_admins = oci_identity_group.security_admins.id
    labs_admins     = oci_identity_group.labs_admins.id
    readonly        = oci_identity_group.readonly.id
  }
}

output "tag_namespace_id" {
  value = oci_identity_tag_namespace.oradba.id
}
