# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Example stack: hub VCN with gateways, DRG, route tables, NSGs
#              and subnets via the naming and hub_network modules.
# Notes......: Thin example - all logic lives in modules/hub_network. Names
#              follow the OCI naming rule (eu-zurich-1, lab, hub ->
#              vcn-zrh-lab-hub-01). Adopting existing resources:
#              docs/landing-zone-adoption.md.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

module "naming" {
  source = "../../modules/naming"

  name_scheme      = "oci"
  region_key       = var.region
  environment_code = var.environment_code
  stack_code       = var.stack_code
}

module "hub_network" {
  source = "../../modules/hub_network"

  compartment_ocid    = var.network_compartment_id
  name_core           = module.naming.lab_name_core
  vcn_cidr            = var.vcn_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  onprem_cidrs        = var.onprem_cidrs

  freeform_tags = {
    project = "${var.org}-labs"
    owner   = var.owner
    env     = var.environment_code
    stack   = var.stack_code
    managed = "terraform"
  }
}

# --- EOF ----------------------------------------------------------------------
