# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Outputs: compartment and group OCIDs and the tag namespace for
#              the downstream stacks (hub-network, site2site-vpn).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "compartment_ids" {
  description = "Map of compartment keys to OCIDs"
  value       = module.landing_zone.compartment_ids
}

output "group_ids" {
  description = "Map of group keys to OCIDs"
  value       = module.landing_zone.group_ids
}

output "tag_namespace_id" {
  description = "OCID of the tag namespace"
  value       = module.landing_zone.tag_namespace_id
}

output "names" {
  description = "Effective display names"
  value       = module.landing_zone.names
}

# --- EOF ----------------------------------------------------------------------
