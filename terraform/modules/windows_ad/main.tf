# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.06.26
# Version....: v0.1.0
# Purpose....: Provision a Windows Server 2022 AD instance with cloudbase-init.
# Notes......: Stack-code "windc". Requires x86 shape (VM.Standard3.Flex).
#              admin_password_secret is base64-encoded for safe tftpl handling.
#              Base64 is not encryption: user_data stays readable via IMDS and the
#              OCI API for the instance lifetime (see README.md).
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0
# ------------------------------------------------------------------------------
# Modified...:
# 2026.06.26 oehrli - initial version
# 2026.11.24 oehrli - ad-lab pinned to a commit + SHA-256, NSG source CIDRs
# 2026.12.11 oehrli - optional Shielded Instance, explicit AD functional level
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# Locals
# ------------------------------------------------------------------------------

locals {
  instance_display_name = "ci-${var.lab_name_core}-dc-01"
  hostname_label        = "windc01"

  netbios_name = upper(split(".", var.domain_name)[0])

  platform_type = startswith(var.shape, "VM.Standard.E") ? "AMD_VM" : "INTEL_VM"

  cloud_init = templatefile("${path.module}/templates/windows_ad-cloudinit.yaml.tftpl", {
    admin_password_b64 = base64encode(var.admin_password_secret)
    domain_name        = var.domain_name
    netbios_name       = local.netbios_name
    company_name       = var.company_name
    lab_name_core      = var.lab_name_core
    ad_lab_ref         = var.ad_lab_scripts_ref
    ad_lab_sha256      = var.ad_lab_scripts_sha256
    ad_domain_mode     = var.ad_domain_mode
  })
}

# ------------------------------------------------------------------------------
# Windows AD Compute Instance
# ------------------------------------------------------------------------------

resource "oci_core_instance" "windows_ad" {
  compartment_id      = var.compartment_ocid
  availability_domain = var.availability_domain
  display_name        = local.instance_display_name
  shape               = var.shape

  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_gbs
  }

  create_vnic_details {
    subnet_id        = var.subnet_id
    assign_public_ip = var.assign_public_ip
    hostname_label   = local.hostname_label
    nsg_ids          = [oci_core_network_security_group.windows_ad.id]
  }

  source_details {
    source_type             = "image"
    source_id               = var.instance_image_ocid
    boot_volume_size_in_gbs = var.boot_volume_size_gbs
  }

  metadata = {
    ssh_authorized_keys = var.ssh_authorized_keys
    user_data           = base64encode(local.cloud_init)
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  is_pv_encryption_in_transit_enabled = true

  # Shielded Instance: the platform type has to match the shape family
  # (VM.Standard.E* = AMD_VM, VM.Standard3/2 = INTEL_VM); WS2022 images are UEFI_64.
  dynamic "platform_config" {
    for_each = var.shielded_instance ? [1] : []
    content {
      type                               = local.platform_type
      is_secure_boot_enabled             = true
      is_trusted_platform_module_enabled = true
      is_measured_boot_enabled           = true
    }
  }

  lifecycle {
    precondition {
      condition     = !var.shielded_instance || can(regex("^VM\\.Standard(\\.E[3-6]|[23])\\.Flex$", var.shape))
      error_message = "shielded_instance needs a VM.Standard.E3-E6.Flex or VM.Standard2/3.Flex shape."
    }
    ignore_changes = [source_details[0].source_id]
  }

  freeform_tags = var.freeform_tags
}

# --- EOF ----------------------------------------------------------------------
