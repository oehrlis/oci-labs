# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Outputs: VCN, DRG, subnet and NSG OCIDs for consumption by
#              downstream stacks (vpn, compute).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "vcn_id" { value = oci_core_vcn.hub.id }
output "drg_id" { value = oci_core_drg.hub.id }
output "public_subnet_id" { value = oci_core_subnet.public.id }
output "private_subnet_id" { value = oci_core_subnet.private.id }
output "nsg_bastion_id" { value = oci_core_network_security_group.bastion.id }
output "nsg_database_id" { value = oci_core_network_security_group.database.id }
