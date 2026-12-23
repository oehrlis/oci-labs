# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: outputs.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2025.11.26
# Version....: v0.1.0
# Purpose....: Module outputs for naming and tagging helpers.
# Notes......: Exposes lab name core and base freeform tags.
# Reference..: https://github.com/oehrlis/oci-labs-infra
# License....: Apache License Version 2.0
# ------------------------------------------------------------------------------
# Modified...:
# 2025.11.26 oehrli - initial version
# ------------------------------------------------------------------------------

# Lab name core string, e.g. chzh-l-odb19eng-01
output "lab_name_core" {
  value = local.lab_name_core
}

# Base freeform tags map for this stack
output "base_freeform_tags" {
  value = local.base_freeform_tags
}

# Region field of the names: zrh, fra, iad, lhr (oci) or region_key as given (legacy)
output "region_code" {
  description = "Region field of the names: the OCI region key for name_scheme oci, region_key as given for legacy."
  value       = var.name_scheme == "oci" ? local.region_code : var.region_key
}

# Resource type codes, e.g. resource_codes.subnet = "sn"
output "resource_codes" {
  description = "Map of resource types to the codes of docs/namingconcept.md (subnet = sn, bucket = bkt, ...)."
  value       = local.resource_codes
}

# oci environment code -> legacy code (lab = l, ws = ws, dev = d, test = t, prod = p)
output "environment_codes" {
  description = "Map of the oci environment codes to their legacy equivalents."
  value       = local.environment_codes
}

# --- EOF ----------------------------------------------------------------------
