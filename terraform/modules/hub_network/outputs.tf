# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Outputs of the hub_network module: VCN, DRG, subnet, route
#              table and NSG OCIDs plus the effective display names.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "vcn_id" {
  description = "OCID of the hub VCN."
  value       = oci_core_vcn.hub.id
}

output "vcn_cidr" {
  description = "CIDR of the hub VCN - one of the remote networks of the on-premises router."
  value       = var.vcn_cidr
}

output "drg_id" {
  description = "OCID of the DRG - input drg_id of site2site_vpn and of lab VCNs (network module)."
  value       = oci_core_drg.hub.id
}

output "drg_attachment_id" {
  description = "OCID of the DRG attachment of the hub VCN."
  value       = oci_core_drg_attachment.hub.id
}

output "public_subnet_id" {
  description = "OCID of the public subnet."
  value       = oci_core_subnet.public.id
}

output "private_subnet_id" {
  description = "OCID of the private subnet."
  value       = oci_core_subnet.private.id
}

output "route_table_ids" {
  description = "OCIDs of the public and private route tables."
  value = {
    public  = oci_core_route_table.public.id
    private = oci_core_route_table.private.id
  }
}

output "nsg_bastion_id" {
  description = "OCID of the bastion NSG (SSH from onprem_cidrs)."
  value       = oci_core_network_security_group.bastion.id
}

output "nsg_database_id" {
  description = "OCID of the database NSG (Oracle Net 1521-1522 from onprem_cidrs)."
  value       = oci_core_network_security_group.database.id
}

output "names" {
  description = "Effective display names (defaults merged with the overrides), keyed like the names input."
  value       = local.name
}

# --- EOF ----------------------------------------------------------------------
