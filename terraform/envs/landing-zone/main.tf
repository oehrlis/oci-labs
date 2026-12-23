# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Example stack: landing zone foundation via the landing_zone
#              module (compartments, IAM groups and policies, tag namespace).
# Notes......: Thin example - all logic lives in modules/landing_zone. Adopting
#              existing resources: docs/landing-zone-adoption.md.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

module "landing_zone" {
  source = "../../modules/landing_zone"

  tenancy_ocid                 = var.tenancy_ocid
  org                          = var.org
  create_enclosing_compartment = var.create_enclosing_compartment

  freeform_tags = {
    project = "${var.org}-labs"
    owner   = var.owner
    env     = "landing-zone"
    managed = "terraform"
  }
}

# --- EOF ----------------------------------------------------------------------
