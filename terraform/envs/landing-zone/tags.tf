# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: tags.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: OCI tag namespace and defined tags (project, env, stack, owner,
#              managed) for OraDBA Labs resources.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

resource "oci_identity_tag_namespace" "oradba" {
  compartment_id = var.tenancy_ocid
  name           = "tns-${local.prefix}-labs"
  description    = "OraDBA Labs tag namespace"
  freeform_tags  = local.common_tags
}

resource "oci_identity_tag" "project" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "project"
  description      = "Project identifier"
}

resource "oci_identity_tag" "env" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "env"
  description      = "Environment: l, ws, d, t, p"
}

resource "oci_identity_tag" "stack" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "stack"
  description      = "Stack/lab type"
}

resource "oci_identity_tag" "owner" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "owner"
  description      = "Resource owner email"
}

resource "oci_identity_tag" "managed" {
  tag_namespace_id = oci_identity_tag_namespace.oradba.id
  name             = "managed"
  description      = "Management method: terraform, manual"
}
