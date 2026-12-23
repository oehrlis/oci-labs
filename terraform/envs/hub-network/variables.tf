# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Input variables for network stack (tenancy credentials, region,
#              org, network compartment OCID and VCN/subnet CIDRs).
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

variable "tenancy_ocid" {
  description = "OCID of the tenancy"
  type        = string
}

variable "user_ocid" {
  description = "OCID of the user"
  type        = string
}

variable "fingerprint" {
  description = "Fingerprint of the API key"
  type        = string
}

variable "private_key_path" {
  description = "Path to the private key file"
  type        = string
}

variable "region" {
  description = "OCI region"
  type        = string
  default     = "eu-zurich-1"
}

variable "environment_code" {
  description = "Environment code in resource names: lab, ws, dev, test or prod"
  type        = string
  default     = "lab"
}

variable "stack_code" {
  description = "Stack code in resource names; the VPN uses the one of the hub"
  type        = string
  default     = "hub"
}

variable "org" {
  description = "Organisation identifier"
  type        = string
  default     = "oradba"
}

variable "owner" {
  description = "Owner email for tagging"
  type        = string
  default     = "owner@example.com"
}

variable "network_compartment_id" {
  description = "OCID of cmp-oradba-network (from landing-zone output)"
  type        = string
}

variable "vcn_cidr" {
  description = "CIDR block for the hub VCN"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR for public subnet"
  type        = string
  default     = "10.0.0.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR for private subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "onprem_cidrs" {
  description = "CIDRs of on-premises networks reached via the DRG (routes plus SSH and Oracle Net NSG rules); empty = none"
  type        = list(string)
  default     = []
}
