# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Outputs: VCN, DRG, subnet and NSG OCIDs for the downstream
#              stacks (site2site-vpn, lab VCNs).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "vcn_id" {
  description = "OCID of the hub VCN"
  value       = module.hub_network.vcn_id
}

output "drg_id" {
  description = "OCID of the DRG (input of site2site-vpn)"
  value       = module.hub_network.drg_id
}

output "public_subnet_id" {
  description = "OCID of the public subnet"
  value       = module.hub_network.public_subnet_id
}

output "private_subnet_id" {
  description = "OCID of the private subnet"
  value       = module.hub_network.private_subnet_id
}

output "nsg_bastion_id" {
  description = "OCID of the bastion NSG"
  value       = module.hub_network.nsg_bastion_id
}

output "nsg_database_id" {
  description = "OCID of the database NSG"
  value       = module.hub_network.nsg_database_id
}

output "names" {
  description = "Effective display names"
  value       = module.hub_network.names
}

# --- EOF ----------------------------------------------------------------------
