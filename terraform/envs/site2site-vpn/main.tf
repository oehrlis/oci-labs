# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Example stack: IPSec Site-to-Site VPN (IKEv2, static routing)
#              between the hub DRG and an on-premises CPE via the naming and
#              site2site_vpn modules.
# Notes......: Thin example - all logic lives in modules/site2site_vpn. The
#              name core is the one of the hub (cpe-zrh-lab-hub-onprem-01).
#              Pre-shared key only via TF_VAR_shared_secret.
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

module "site2site_vpn" {
  source = "../../modules/site2site_vpn"

  compartment_ocid = var.network_compartment_id
  drg_id           = var.drg_id
  name_core        = module.naming.lab_name_core
  cpe_ip_address   = var.cpe_ip_address
  onprem_cidrs     = var.onprem_cidrs
  oci_cidrs        = var.oci_cidrs
  shared_secret    = var.shared_secret

  freeform_tags = {
    project = "${var.org}-labs"
    owner   = var.owner
    env     = var.environment_code
    stack   = var.stack_code
    managed = "terraform"
  }
}

# --- EOF ----------------------------------------------------------------------
