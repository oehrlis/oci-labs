# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Input variables for the site2site_vpn module (CPE, IPSec
#              connection, two tunnels).
# Notes......: shared_secret has no default and is sensitive - pass it via
#              TF_VAR_shared_secret (e.g. from op read), never in a tfvars file.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

variable "compartment_ocid" {
  type        = string
  description = "Compartment OCID for the CPE and the IPSec connection, usually the network compartment of the landing zone."
}

variable "drg_id" {
  type        = string
  description = "OCID of the DRG that terminates the IPSec connection (hub_network output drg_id)."
}

variable "name_core" {
  type        = string
  description = "Core name segment; resources are named {resource}-{name_core}-{site_name}-01, tunnels ...-t1 and ...-t2."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.name_core))
    error_message = "name_core must be lowercase alphanumeric with hyphens, e.g. zrh-lab-hub."
  }
}

variable "site_name" {
  type        = string
  description = "Component segment for the on-premises site in the default names."
  default     = "onprem"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,15}$", var.site_name))
    error_message = "site_name must be lowercase alphanumeric, 2-16 characters."
  }
}

variable "freeform_tags" {
  type        = map(string)
  description = "Freeform tags on the CPE and the IPSec connection."
  default     = {}
}

variable "cpe_ip_address" {
  type        = string
  description = "Public IPv4 address of the on-premises IPSec router (CPE); also used as IKE local identifier."

  validation {
    condition     = can(cidrnetmask("${var.cpe_ip_address}/32"))
    error_message = "cpe_ip_address must be an IPv4 address, e.g. 203.0.113.10."
  }
}

variable "cpe_device_shape_id" {
  type        = string
  description = "CPE device shape OCID; null = the first shape OCI returns (behaviour of the former stack)."
  default     = null
}

variable "onprem_cidrs" {
  type        = list(string)
  description = "CIDRs of the on-premises networks - static routes of the IPSec connection."

  validation {
    condition     = length(var.onprem_cidrs) > 0 && alltrue([for c in var.onprem_cidrs : can(cidrnetmask(c))])
    error_message = "onprem_cidrs must contain at least one valid IPv4 CIDR."
  }
}

variable "oci_cidrs" {
  type        = list(string)
  description = "OCI VCN CIDRs the on-premises router routes into the tunnels; only passed through to the router_config output."
  default     = []
}

variable "shared_secret" {
  type        = string
  description = "IPSec pre-shared key for both tunnels. No default - set TF_VAR_shared_secret from a secret store."
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9 ]{1,255}$", var.shared_secret))
    error_message = "shared_secret must be 1-255 characters, letters, digits and spaces only (OCI restriction)."
  }
}

# Display names. null = default derived from name_core and site_name.
# A map, not an object with optional attributes: an object silently drops a
# misspelt key, the validation below rejects it.
variable "names" {
  type        = map(string)
  description = "Display name overrides keyed by cpe, ipsec, tunnel_1, tunnel_2; missing keys keep the default name."
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for k in keys(var.names) : contains(["cpe", "ipsec", "tunnel_1", "tunnel_2"], k)])
    error_message = "names: unknown key - allowed are cpe, ipsec, tunnel_1, tunnel_2."
  }
}

# --- EOF ----------------------------------------------------------------------
