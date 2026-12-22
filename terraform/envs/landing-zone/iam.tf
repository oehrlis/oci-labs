# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: iam.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: IAM groups and policies for admin, network-admin, labs-admin and
#              read-only access to OraDBA Labs compartments.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# Groups
resource "oci_identity_group" "admins" {
  compartment_id = var.tenancy_ocid
  name           = "grp-${local.prefix}-admins"
  description    = "OraDBA tenant administrators (break-glass)"
  freeform_tags  = local.common_tags
}

resource "oci_identity_group" "network_admins" {
  compartment_id = var.tenancy_ocid
  name           = "grp-${local.prefix}-network-admins"
  description    = "OraDBA network compartment administrators"
  freeform_tags  = local.common_tags
}

resource "oci_identity_group" "security_admins" {
  compartment_id = var.tenancy_ocid
  name           = "grp-${local.prefix}-security-admins"
  description    = "OraDBA security compartment administrators"
  freeform_tags  = local.common_tags
}

resource "oci_identity_group" "labs_admins" {
  compartment_id = var.tenancy_ocid
  name           = "grp-${local.prefix}-labs-admins"
  description    = "OraDBA labs compartment administrators"
  freeform_tags  = local.common_tags
}

resource "oci_identity_group" "readonly" {
  compartment_id = var.tenancy_ocid
  name           = "grp-${local.prefix}-readonly"
  description    = "OraDBA read-only access"
  freeform_tags  = local.common_tags
}

# Policies
resource "oci_identity_policy" "admins" {
  compartment_id = var.tenancy_ocid
  name           = "pol-${local.prefix}-admins"
  description    = "OraDBA admin group policies"
  freeform_tags  = local.common_tags
  statements = [
    "Allow group grp-${local.prefix}-admins to manage all-resources in tenancy",
  ]
}

resource "oci_identity_policy" "network" {
  compartment_id = var.tenancy_ocid
  name           = "pol-${local.prefix}-network"
  description    = "OraDBA network admin policies"
  freeform_tags  = local.common_tags

  # Use OCIDs instead of names to avoid path resolution issues
  statements = [
    "Allow group grp-${local.prefix}-network-admins to manage virtual-network-family in compartment id ${oci_identity_compartment.network.id}",
    "Allow group grp-${local.prefix}-network-admins to manage drgs in compartment id ${oci_identity_compartment.network.id}",
    "Allow group grp-${local.prefix}-network-admins to manage ipsec-connections in compartment id ${oci_identity_compartment.network.id}",
    "Allow group grp-${local.prefix}-network-admins to manage cpes in compartment id ${oci_identity_compartment.network.id}",
    "Allow group grp-${local.prefix}-network-admins to read all-resources in tenancy",
  ]

  depends_on = [oci_identity_compartment.network]
}

resource "oci_identity_policy" "labs" {
  compartment_id = var.tenancy_ocid
  name           = "pol-${local.prefix}-labs"
  description    = "OraDBA labs admin policies"
  freeform_tags  = local.common_tags

  statements = [
    "Allow group grp-${local.prefix}-labs-admins to manage all-resources in compartment id ${oci_identity_compartment.labs.id}",
    "Allow group grp-${local.prefix}-labs-admins to manage all-resources in compartment id ${oci_identity_compartment.demo.id}",
    "Allow group grp-${local.prefix}-labs-admins to use virtual-network-family in compartment id ${oci_identity_compartment.network.id}",
    "Allow group grp-${local.prefix}-labs-admins to read all-resources in tenancy",
  ]

  depends_on = [
    oci_identity_compartment.labs,
    oci_identity_compartment.demo,
    oci_identity_compartment.network,
  ]
}

resource "oci_identity_policy" "readonly" {
  compartment_id = var.tenancy_ocid
  name           = "pol-${local.prefix}-readonly"
  description    = "OraDBA read-only policies"
  freeform_tags  = local.common_tags
  statements = [
    "Allow group grp-${local.prefix}-readonly to read all-resources in tenancy",
  ]
}
