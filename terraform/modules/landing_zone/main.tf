# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Landing zone foundation: compartment hierarchy, IAM groups and
#              policies, tag namespace with five tag keys.
# Notes......: Resource addresses match the former terraform/envs/landing-zone
#              root module, so adoption needs only the module prefix in the
#              moved blocks. Root, security, network and labs compartments
#              carry prevent_destroy.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# Locals - names and descriptions (default unless overridden)
# ------------------------------------------------------------------------------

locals {
  default_names = {
    compartment_root          = "cmp-${var.org}-root"
    compartment_security      = "cmp-${var.org}-security"
    compartment_network       = "cmp-${var.org}-network"
    compartment_labs          = "cmp-${var.org}-labs"
    compartment_labs_compute  = "cmp-${var.org}-labs-compute"
    compartment_labs_database = "cmp-${var.org}-labs-database"
    compartment_labs_sandbox  = "cmp-${var.org}-labs-sandbox"
    compartment_demo          = "cmp-${var.org}-demo"
    group_admins              = "grp-${var.org}-admins"
    group_network_admins      = "grp-${var.org}-network-admins"
    group_security_admins     = "grp-${var.org}-security-admins"
    group_labs_admins         = "grp-${var.org}-labs-admins"
    group_readonly            = "grp-${var.org}-readonly"
    policy_admins             = "pol-${var.org}-admins"
    policy_network            = "pol-${var.org}-network"
    policy_labs               = "pol-${var.org}-labs"
    policy_readonly           = "pol-${var.org}-readonly"
    tag_namespace             = "tns-${var.org}-labs"
  }

  default_descriptions = {
    compartment_root          = "Landing zone - enclosing compartment"
    compartment_security      = "Landing zone - security: IAM, Vault, Secrets, Audit"
    compartment_network       = "Landing zone - network: VCN, DRG, IPSec, gateways"
    compartment_labs          = "Landing zone - lab workloads parent"
    compartment_labs_compute  = "Landing zone - compute instances"
    compartment_labs_database = "Landing zone - ADB, DB systems, Data Safe"
    compartment_labs_sandbox  = "Landing zone - temporary / throwaway resources"
    compartment_demo          = "Landing zone - demo resources for presentations"
    group_admins              = "Tenant administrators (break-glass)"
    group_network_admins      = "Network compartment administrators"
    group_security_admins     = "Security compartment administrators"
    group_labs_admins         = "Labs compartment administrators"
    group_readonly            = "Read-only access"
    policy_admins             = "Admin group policies"
    policy_network            = "Network admin policies"
    policy_labs               = "Labs admin policies"
    policy_readonly           = "Read-only policies"
    tag_namespace             = "Landing zone tag namespace"
    tag_project               = "Project identifier"
    tag_env                   = "Environment: lab, ws, dev, test, prod"
    tag_stack                 = "Stack/lab type"
    tag_owner                 = "Resource owner email"
    tag_managed               = "Management method: terraform, manual"
  }

  # Override wins when set - coalesce skips the null of an unset attribute
  name = { for k, v in local.default_names : k => coalesce(lookup(var.names, k, null), v) }
  desc = { for k, v in local.default_descriptions : k => coalesce(lookup(var.descriptions, k, null), v) }

  parent_compartment_id = var.create_enclosing_compartment ? oci_identity_compartment.root[0].id : var.tenancy_ocid
}

# ------------------------------------------------------------------------------
# Compartments
# ------------------------------------------------------------------------------

resource "oci_identity_compartment" "root" {
  count          = var.create_enclosing_compartment ? 1 : 0
  compartment_id = var.tenancy_ocid
  name           = local.name.compartment_root
  description    = local.desc.compartment_root
  freeform_tags  = var.freeform_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "security" {
  compartment_id = local.parent_compartment_id
  name           = local.name.compartment_security
  description    = local.desc.compartment_security
  freeform_tags  = var.freeform_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "network" {
  compartment_id = local.parent_compartment_id
  name           = local.name.compartment_network
  description    = local.desc.compartment_network
  freeform_tags  = var.freeform_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "labs" {
  compartment_id = local.parent_compartment_id
  name           = local.name.compartment_labs
  description    = local.desc.compartment_labs
  freeform_tags  = var.freeform_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "labs_compute" {
  compartment_id = oci_identity_compartment.labs.id
  name           = local.name.compartment_labs_compute
  description    = local.desc.compartment_labs_compute
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_compartment" "labs_database" {
  compartment_id = oci_identity_compartment.labs.id
  name           = local.name.compartment_labs_database
  description    = local.desc.compartment_labs_database
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_compartment" "labs_sandbox" {
  compartment_id = oci_identity_compartment.labs.id
  name           = local.name.compartment_labs_sandbox
  description    = local.desc.compartment_labs_sandbox
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_compartment" "demo" {
  compartment_id = local.parent_compartment_id
  name           = local.name.compartment_demo
  description    = local.desc.compartment_demo
  freeform_tags  = var.freeform_tags
}

# ------------------------------------------------------------------------------
# IAM groups (membership is managed outside Terraform)
# ------------------------------------------------------------------------------

resource "oci_identity_group" "admins" {
  compartment_id = var.tenancy_ocid
  name           = local.name.group_admins
  description    = local.desc.group_admins
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_group" "network_admins" {
  compartment_id = var.tenancy_ocid
  name           = local.name.group_network_admins
  description    = local.desc.group_network_admins
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_group" "security_admins" {
  compartment_id = var.tenancy_ocid
  name           = local.name.group_security_admins
  description    = local.desc.group_security_admins
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_group" "labs_admins" {
  compartment_id = var.tenancy_ocid
  name           = local.name.group_labs_admins
  description    = local.desc.group_labs_admins
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_group" "readonly" {
  compartment_id = var.tenancy_ocid
  name           = local.name.group_readonly
  description    = local.desc.group_readonly
  freeform_tags  = var.freeform_tags
}

# ------------------------------------------------------------------------------
# IAM policies - statements refer to the group names above and to compartment
# OCIDs (no path resolution)
# ------------------------------------------------------------------------------

resource "oci_identity_policy" "admins" {
  compartment_id = var.tenancy_ocid
  name           = local.name.policy_admins
  description    = local.desc.policy_admins
  freeform_tags  = var.freeform_tags
  statements = [
    "Allow group ${local.name.group_admins} to manage all-resources in tenancy",
  ]
}

resource "oci_identity_policy" "network" {
  compartment_id = var.tenancy_ocid
  name           = local.name.policy_network
  description    = local.desc.policy_network
  freeform_tags  = var.freeform_tags

  statements = [
    "Allow group ${local.name.group_network_admins} to manage virtual-network-family in compartment id ${oci_identity_compartment.network.id}",
    "Allow group ${local.name.group_network_admins} to manage drgs in compartment id ${oci_identity_compartment.network.id}",
    "Allow group ${local.name.group_network_admins} to manage ipsec-connections in compartment id ${oci_identity_compartment.network.id}",
    "Allow group ${local.name.group_network_admins} to manage cpes in compartment id ${oci_identity_compartment.network.id}",
    "Allow group ${local.name.group_network_admins} to read all-resources in tenancy",
  ]

  depends_on = [oci_identity_compartment.network, oci_identity_group.network_admins]
}

resource "oci_identity_policy" "labs" {
  compartment_id = var.tenancy_ocid
  name           = local.name.policy_labs
  description    = local.desc.policy_labs
  freeform_tags  = var.freeform_tags

  statements = [
    "Allow group ${local.name.group_labs_admins} to manage all-resources in compartment id ${oci_identity_compartment.labs.id}",
    "Allow group ${local.name.group_labs_admins} to manage all-resources in compartment id ${oci_identity_compartment.demo.id}",
    "Allow group ${local.name.group_labs_admins} to use virtual-network-family in compartment id ${oci_identity_compartment.network.id}",
    "Allow group ${local.name.group_labs_admins} to read all-resources in tenancy",
  ]

  depends_on = [
    oci_identity_compartment.labs,
    oci_identity_compartment.demo,
    oci_identity_compartment.network,
    oci_identity_group.labs_admins,
  ]
}

resource "oci_identity_policy" "readonly" {
  compartment_id = var.tenancy_ocid
  name           = local.name.policy_readonly
  description    = local.desc.policy_readonly
  freeform_tags  = var.freeform_tags
  statements = [
    "Allow group ${local.name.group_readonly} to read all-resources in tenancy",
  ]

  depends_on = [oci_identity_group.readonly]
}

# ------------------------------------------------------------------------------
# Tag namespace and tag keys. The address "oradba" is kept from the former root
# module so that adoption needs no rename.
# ------------------------------------------------------------------------------

resource "oci_identity_tag_namespace" "oradba" {
  compartment_id = var.tenancy_ocid
  name           = local.name.tag_namespace
  description    = local.desc.tag_namespace
  freeform_tags  = var.freeform_tags
}

resource "oci_identity_tag" "project" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "project"
  description      = local.desc.tag_project
}

resource "oci_identity_tag" "env" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "env"
  description      = local.desc.tag_env
}

resource "oci_identity_tag" "stack" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "stack"
  description      = local.desc.tag_stack
}

resource "oci_identity_tag" "owner" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "owner"
  description      = local.desc.tag_owner
}

resource "oci_identity_tag" "managed" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "managed"
  description      = local.desc.tag_managed
}

# --- EOF ----------------------------------------------------------------------
