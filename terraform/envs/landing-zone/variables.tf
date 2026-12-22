# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Input variables for landing-zone stack (tenancy credentials,
#              region, org identifier, owner, enclosing compartment flag).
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

variable "org" {
  description = "Organisation identifier used in resource names"
  type        = string
  default     = "oradba"
}

variable "owner" {
  description = "Owner email for tagging"
  type        = string
  default     = "owner@example.com"
}

variable "create_enclosing_compartment" {
  description = "Create root enclosing compartment (recommended)"
  type        = bool
  default     = true
}
