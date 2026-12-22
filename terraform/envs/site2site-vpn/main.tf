# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: IPSec VPN connection (IKEv2, static routing) between OCI DRG and
#              an on-premises CPE with two redundant tunnels.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# Customer Premises Equipment - the on-premises IPSec router
resource "oci_core_cpe" "onprem" {
  compartment_id = var.network_compartment_id
  display_name   = "cpe-${local.name}-onprem-01"
  ip_address     = var.cpe_ip_address
  freeform_tags  = local.common_tags

  # Generic CPE vendor shape - OCI derives the IKE configuration from it
  cpe_device_shape_id = data.oci_core_cpe_device_shapes.all.cpe_device_shapes[0].cpe_device_shape_id
}

# IPSec Connection
resource "oci_core_ipsec" "onprem" {
  compartment_id = var.network_compartment_id
  cpe_id         = oci_core_cpe.onprem.id
  drg_id         = var.drg_id
  display_name   = "ipsec-${local.name}-onprem-01"
  freeform_tags  = local.common_tags

  static_routes = var.onprem_cidrs

  # Use IKEv2
  cpe_local_identifier      = var.cpe_ip_address
  cpe_local_identifier_type = "IP_ADDRESS"
}

# IPSec Tunnel 1 configuration
resource "oci_core_ipsec_connection_tunnel_management" "tunnel1" {
  ipsec_id  = oci_core_ipsec.onprem.id
  tunnel_id = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[0].id

  display_name  = "ipsec-${local.name}-onprem-t1"
  routing       = "STATIC"
  ike_version   = "V2"
  shared_secret = var.shared_secret

  phase_one_details {
    is_custom_phase_one_config = false
  }
  phase_two_details {
    is_custom_phase_two_config = false
    is_pfs_enabled             = true
  }
}

# IPSec Tunnel 2 configuration (redundant)
resource "oci_core_ipsec_connection_tunnel_management" "tunnel2" {
  ipsec_id  = oci_core_ipsec.onprem.id
  tunnel_id = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[1].id

  display_name  = "ipsec-${local.name}-onprem-t2"
  routing       = "STATIC"
  ike_version   = "V2"
  shared_secret = var.shared_secret

  phase_one_details {
    is_custom_phase_one_config = false
  }
  phase_two_details {
    is_custom_phase_two_config = false
    is_pfs_enabled             = true
  }
}

# Data sources
data "oci_core_cpe_device_shapes" "all" {}

data "oci_core_ipsec_connection_tunnels" "onprem" {
  ipsec_id = oci_core_ipsec.onprem.id
}
