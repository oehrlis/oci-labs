# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: variables.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Input variables for the landing_zone module (compartments, IAM
#              groups and policies, tag namespace).
# Notes......: Every display name and description can be overridden, so that
#              existing resources can be adopted without a change (see
#              docs/landing-zone-adoption.md).
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

variable "tenancy_ocid" {
  type        = string
  description = "OCID of the tenancy. Groups, policies and the tag namespace live in the root compartment."
}

variable "org" {
  type        = string
  description = "Organisation code in the landing zone names {resource}-{org}-{purpose}, e.g. oradba."

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,15}$", var.org))
    error_message = "org must be lowercase alphanumeric, 2-16 characters, starting with a letter."
  }
}

variable "create_enclosing_compartment" {
  type        = bool
  description = "Create the enclosing compartment cmp-<org>-root below the tenancy; false puts the compartments directly below the tenancy root."
  default     = true
}

variable "freeform_tags" {
  type        = map(string)
  description = "Freeform tags on every compartment, group, policy and the tag namespace."
  default     = {}
}

# Display names. null = default {resource}-{org}-{purpose}. Override to adopt
# resources that already carry other names.
# A map, not an object with optional attributes: an object silently drops a
# misspelt key, the validation below rejects it. Keys: see README.
variable "names" {
  type        = map(string)
  description = "Display name overrides keyed by resource (compartment_root, ..., group_admins, ..., policy_admins, ..., tag_namespace); missing keys keep the default name."
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([for k in keys(var.names) : contains([
      "compartment_root", "compartment_security", "compartment_network", "compartment_labs",
      "compartment_labs_compute", "compartment_labs_database", "compartment_labs_sandbox", "compartment_demo",
      "group_admins", "group_network_admins", "group_security_admins", "group_labs_admins", "group_readonly",
      "policy_admins", "policy_network", "policy_labs", "policy_readonly", "tag_namespace",
    ], k)])
    error_message = "names: unknown key - see the key list in modules/landing_zone/README.md."
  }
}

# Descriptions are part of the resource as well - a different text shows up as
# an in-place update in terraform plan.
variable "descriptions" {
  type        = map(string)
  description = "Description overrides, keys of names plus tag_project, tag_env, tag_stack, tag_owner, tag_managed; missing keys keep the default text."
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([for k in keys(var.descriptions) : contains([
      "compartment_root", "compartment_security", "compartment_network", "compartment_labs",
      "compartment_labs_compute", "compartment_labs_database", "compartment_labs_sandbox", "compartment_demo",
      "group_admins", "group_network_admins", "group_security_admins", "group_labs_admins", "group_readonly",
      "policy_admins", "policy_network", "policy_labs", "policy_readonly", "tag_namespace",
      "tag_project", "tag_env", "tag_stack", "tag_owner", "tag_managed",
    ], k)])
    error_message = "descriptions: unknown key - see the key list in modules/landing_zone/README.md."
  }
}

# --- EOF ----------------------------------------------------------------------
