# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Input variables for the hub_network module (hub VCN, gateways,
#              DRG, route tables, NSGs, subnets).
# Notes......: Inputs follow the network module (compartment_ocid,
#              freeform_tags, name core). Every display name and DNS label
#              can be overridden for the adoption of existing resources.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

variable "compartment_ocid" {
  type        = string
  description = "Compartment OCID for all hub resources, usually the network compartment of the landing zone."
}

variable "name_core" {
  type        = string
  description = "Core name segment; resources are named {resource}-{name_core}[-{component}]-01, e.g. zrh-lab-hub -> vcn-zrh-lab-hub-01, sn-zrh-lab-hub-public-01."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.name_core))
    error_message = "name_core must be lowercase alphanumeric with hyphens, e.g. zrh-lab-hub."
  }
}

variable "freeform_tags" {
  type        = map(string)
  description = "Freeform tags on every hub resource."
  default     = {}
}

variable "vcn_cidr" {
  type        = string
  description = "CIDR block of the hub VCN."
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrnetmask(var.vcn_cidr))
    error_message = "vcn_cidr must be a valid IPv4 CIDR."
  }
}

variable "public_subnet_cidr" {
  type        = string
  description = "CIDR of the public subnet (inside vcn_cidr)."
  default     = "10.0.0.0/24"
}

variable "private_subnet_cidr" {
  type        = string
  description = "CIDR of the private subnet (inside vcn_cidr)."
  default     = "10.0.1.0/24"
}

variable "onprem_cidrs" {
  type        = list(string)
  description = "CIDRs of on-premises networks reached via the DRG: one route per CIDR in both route tables plus SSH and Oracle Net NSG ingress. Empty = none."
  default     = []

  validation {
    condition     = alltrue([for c in var.onprem_cidrs : can(cidrnetmask(c))])
    error_message = "onprem_cidrs must contain valid IPv4 CIDRs, e.g. 192.0.2.0/24."
  }
}

# DNS labels cannot change in place - a different value replaces the VCN or
# subnet. Set them to the existing values when adopting resources.
variable "vcn_dns_label" {
  type        = string
  description = "DNS label of the hub VCN (1-15 alphanumeric characters, starting with a letter). Changing it replaces the VCN."
  default     = "hub"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,14}$", var.vcn_dns_label))
    error_message = "vcn_dns_label must be 1-15 lowercase alphanumeric characters, starting with a letter."
  }
}

variable "public_subnet_dns_label" {
  type        = string
  description = "DNS label of the public subnet. Changing it replaces the subnet."
  default     = "public"
}

variable "private_subnet_dns_label" {
  type        = string
  description = "DNS label of the private subnet. Changing it replaces the subnet."
  default     = "private"
}

# Display names. null = default derived from name_core.
# A map, not an object with optional attributes: an object silently drops a
# misspelt key, the validation below rejects it.
variable "names" {
  type        = map(string)
  description = "Display name overrides keyed by vcn, internet_gateway, nat_gateway, service_gateway, drg, drg_attachment, route_table_public, route_table_private, nsg_bastion, nsg_database, subnet_public, subnet_private; missing keys keep the default name."
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([for k in keys(var.names) : contains([
      "vcn", "internet_gateway", "nat_gateway", "service_gateway", "drg", "drg_attachment",
      "route_table_public", "route_table_private", "nsg_bastion", "nsg_database",
      "subnet_public", "subnet_private",
    ], k)])
    error_message = "names: unknown key - allowed are vcn, internet_gateway, nat_gateway, service_gateway, drg, drg_attachment, route_table_public, route_table_private, nsg_bastion, nsg_database, subnet_public, subnet_private."
  }
}

# --- EOF ----------------------------------------------------------------------
