# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: compartments.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: OCI IAM compartment hierarchy for OraDBA Labs (root, security,
#              network, labs sub-compartments, demo).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# Enclosing compartment
resource "oci_identity_compartment" "root" {
  count          = var.create_enclosing_compartment ? 1 : 0
  compartment_id = var.tenancy_ocid
  name           = "cmp-${local.prefix}-root"
  description    = "OraDBA Labs - Enclosing compartment"
  freeform_tags  = local.common_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "security" {
  compartment_id = local.parent_compartment_id
  name           = "cmp-${local.prefix}-security"
  description    = "OraDBA Labs - Security: IAM, Vault, Secrets, Audit"
  freeform_tags  = local.common_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "network" {
  compartment_id = local.parent_compartment_id
  name           = "cmp-${local.prefix}-network"
  description    = "OraDBA Labs - Network: VCN, DRG, IPSec, Gateways"
  freeform_tags  = local.common_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "labs" {
  compartment_id = local.parent_compartment_id
  name           = "cmp-${local.prefix}-labs"
  description    = "OraDBA Labs - Lab workloads parent"
  freeform_tags  = local.common_tags
  lifecycle { prevent_destroy = true }
}

resource "oci_identity_compartment" "labs_compute" {
  compartment_id = oci_identity_compartment.labs.id
  name           = "cmp-${local.prefix}-labs-compute"
  description    = "OraDBA Labs - Compute instances"
  freeform_tags  = local.common_tags
}

resource "oci_identity_compartment" "labs_database" {
  compartment_id = oci_identity_compartment.labs.id
  name           = "cmp-${local.prefix}-labs-database"
  description    = "OraDBA Labs - ADB, DB Systems, Data Safe"
  freeform_tags  = local.common_tags
}

resource "oci_identity_compartment" "labs_sandbox" {
  compartment_id = oci_identity_compartment.labs.id
  name           = "cmp-${local.prefix}-labs-sandbox"
  description    = "OraDBA Labs - Temporary / throwaway resources"
  freeform_tags  = local.common_tags
}

resource "oci_identity_compartment" "demo" {
  compartment_id = local.parent_compartment_id
  name           = "cmp-${local.prefix}-demo"
  description    = "OraDBA Labs - Demo resources for presentations"
  freeform_tags  = local.common_tags
}
