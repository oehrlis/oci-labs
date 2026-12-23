# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: 0.3.0
# Purpose....: Outputs: CPE and IPSec OCIDs, OCI tunnel endpoints and the
#              values for the on-premises router.
# Notes......: The pre-shared key output is sensitive.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "cpe_id" {
  description = "OCID of the CPE (the on-premises router)"
  value       = module.site2site_vpn.cpe_id
}

output "ipsec_id" {
  description = "OCID of the IPSec connection"
  value       = module.site2site_vpn.ipsec_id
}

output "tunnel1_ip" {
  description = "OCI VPN endpoint of tunnel 1 - configure on the on-premises router"
  value       = module.site2site_vpn.tunnel1_ip
}

output "tunnel2_ip" {
  description = "OCI VPN endpoint of tunnel 2 - configure on the on-premises router"
  value       = module.site2site_vpn.tunnel2_ip
}

output "router_config" {
  description = "Values for the on-premises router (no secret)"
  value       = module.site2site_vpn.router_config
}

output "tunnel1_shared_secret" {
  description = "Tunnel 1 shared secret - for verification only"
  value       = module.site2site_vpn.tunnel1_shared_secret
  sensitive   = true
}

# --- EOF ----------------------------------------------------------------------
