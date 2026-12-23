# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Outputs of the site2site_vpn module: CPE and IPSec OCIDs, OCI
#              tunnel endpoints and the values for the on-premises router.
# Notes......: Every output that carries the pre-shared key is sensitive.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "cpe_id" {
  description = "OCID of the CPE (the on-premises router)."
  value       = oci_core_cpe.onprem.id
}

output "ipsec_id" {
  description = "OCID of the IPSec connection."
  value       = oci_core_ipsec.onprem.id
}

output "tunnel1_ip" {
  description = "OCI VPN endpoint of tunnel 1 - peer address on the on-premises router."
  value       = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[0].vpn_ip
}

output "tunnel2_ip" {
  description = "OCI VPN endpoint of tunnel 2 - peer address on the on-premises router."
  value       = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[1].vpn_ip
}

output "router_config" {
  description = "Values for the on-premises router: OCI peers, local networks (onprem_cidrs) and remote networks (oci_cidrs). No secret."
  value = {
    tunnel_peers    = [for t in data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels : t.vpn_ip]
    local_networks  = var.onprem_cidrs
    remote_networks = var.oci_cidrs
    ike_version     = "IKEv2"
    routing         = "static"
  }
}

output "tunnel1_shared_secret" {
  description = "Pre-shared key of tunnel 1 as stored by OCI - for verification only."
  value       = oci_core_ipsec_connection_tunnel_management.tunnel1.shared_secret
  sensitive   = true
}

output "names" {
  description = "Effective display names (defaults merged with the overrides)."
  value       = local.name
}

# --- EOF ----------------------------------------------------------------------
