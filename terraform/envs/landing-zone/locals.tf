# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: locals.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Local values: prefix, parent compartment ID and common freeform
#              tags for landing-zone stack.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

locals {
  prefix = var.org

  parent_compartment_id = var.create_enclosing_compartment ? oci_identity_compartment.root[0].id : var.tenancy_ocid

  common_tags = {
    project = "${var.org}-labs"
    owner   = var.owner
    env     = "landing-zone"
    managed = "terraform"
  }
}
