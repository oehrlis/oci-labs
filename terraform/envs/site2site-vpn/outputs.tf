# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Outputs: CPE OCID, IPSec OCID and OCI VPN tunnel IPs for
#              configuration on the on-premises router.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

output "cpe_id" {
  description = "OCID of the CPE (the on-premises router)"
  value       = oci_core_cpe.onprem.id
}

output "ipsec_id" {
  description = "OCID of the IPSec connection"
  value       = oci_core_ipsec.onprem.id
}

output "tunnel1_ip" {
  description = "OCI VPN IP for tunnel 1 — configure on on-premises router"
  value       = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[0].vpn_ip
}

output "tunnel2_ip" {
  description = "OCI VPN IP for tunnel 2 — configure on on-premises router"
  value       = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[1].vpn_ip
}

output "tunnel1_shared_secret" {
  description = "Tunnel 1 shared secret — for verification only"
  value       = oci_core_ipsec_connection_tunnel_management.tunnel1.shared_secret
  sensitive   = true
}
