# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: IPSec Site-to-Site VPN (IKEv2, static routing) between a DRG
#              and an on-premises CPE with two redundant tunnels.
# Notes......: Resource addresses match the former terraform/envs/site2site-vpn
#              root module, so adoption needs only the module prefix in the
#              moved blocks. The pre-shared key ends up in the Terraform state
#              in clear text - keep the state private and encrypted.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# Locals - names (default unless overridden)
# ------------------------------------------------------------------------------

locals {
  default_names = {
    cpe      = "cpe-${var.name_core}-${var.site_name}-01"
    ipsec    = "ipsec-${var.name_core}-${var.site_name}-01"
    tunnel_1 = "ipsec-${var.name_core}-${var.site_name}-t1"
    tunnel_2 = "ipsec-${var.name_core}-${var.site_name}-t2"
  }

  # Override wins when set - coalesce skips the null of an unset attribute
  name = { for k, v in local.default_names : k => coalesce(lookup(var.names, k, null), v) }

  cpe_device_shape_id = coalesce(var.cpe_device_shape_id, data.oci_core_cpe_device_shapes.all.cpe_device_shapes[0].cpe_device_shape_id)
}

data "oci_core_cpe_device_shapes" "all" {}

# ------------------------------------------------------------------------------
# CPE and IPSec connection
# ------------------------------------------------------------------------------

# Customer Premises Equipment - the on-premises IPSec router
resource "oci_core_cpe" "onprem" {
  compartment_id      = var.compartment_ocid
  display_name        = local.name.cpe
  ip_address          = var.cpe_ip_address
  cpe_device_shape_id = local.cpe_device_shape_id
  freeform_tags       = var.freeform_tags
}

resource "oci_core_ipsec" "onprem" {
  compartment_id = var.compartment_ocid
  cpe_id         = oci_core_cpe.onprem.id
  drg_id         = var.drg_id
  display_name   = local.name.ipsec
  freeform_tags  = var.freeform_tags

  static_routes = var.onprem_cidrs

  cpe_local_identifier      = var.cpe_ip_address
  cpe_local_identifier_type = "IP_ADDRESS"
}

# OCI creates both tunnels with the connection; they are read back here
data "oci_core_ipsec_connection_tunnels" "onprem" {
  ipsec_id = oci_core_ipsec.onprem.id
}

# ------------------------------------------------------------------------------
# Tunnels - IKEv2, static routing, PFS, OCI default crypto
# ------------------------------------------------------------------------------

resource "oci_core_ipsec_connection_tunnel_management" "tunnel1" {
  ipsec_id  = oci_core_ipsec.onprem.id
  tunnel_id = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[0].id

  display_name  = local.name.tunnel_1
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

resource "oci_core_ipsec_connection_tunnel_management" "tunnel2" {
  ipsec_id  = oci_core_ipsec.onprem.id
  tunnel_id = data.oci_core_ipsec_connection_tunnels.onprem.ip_sec_connection_tunnels[1].id

  display_name  = local.name.tunnel_2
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

# --- EOF ----------------------------------------------------------------------
