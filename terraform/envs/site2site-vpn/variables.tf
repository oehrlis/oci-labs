# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Input variables for vpn stack (tenancy credentials, DRG OCID,
#              CPE IP, on-premises/OCI CIDRs and IPSec pre-shared key).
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
  description = "OCID of cmp-oradba-network"
  type        = string
}

variable "drg_id" {
  description = "OCID of the DRG (from network output)"
  type        = string
}

variable "cpe_ip_address" {
  description = "Public IP of the on-premises IPSec router (CPE)"
  type        = string
}

variable "onprem_cidrs" {
  description = "CIDRs of the on-premises networks reached via IPSec (static routes)"
  type        = list(string)
}

variable "oci_cidrs" {
  description = "OCI VCN CIDRs accessible from on-premises"
  type        = list(string)
  default = [
    "10.0.0.0/16",
  ]
}

variable "shared_secret" {
  description = "IPSec pre-shared key (use TF_VAR_shared_secret env var)"
  type        = string
  sensitive   = true
}
