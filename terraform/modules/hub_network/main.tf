# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.23
# Version....: v0.1.0
# Purpose....: Hub VCN with Internet, NAT and Service Gateway, DRG and DRG
#              attachment, public and private route tables, bastion and
#              database NSGs, public and private subnet.
# Notes......: Resource addresses match the former terraform/envs/hub-network
#              root module, so adoption needs only the module prefix in the
#              moved blocks. Lab VCNs use the network module instead and
#              attach to the DRG of this hub (network: drg_id).
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# Locals - names (default unless overridden)
# ------------------------------------------------------------------------------

locals {
  default_names = {
    vcn                 = "vcn-${var.name_core}-01"
    internet_gateway    = "igw-${var.name_core}-01"
    nat_gateway         = "ngw-${var.name_core}-01"
    service_gateway     = "sgw-${var.name_core}-01"
    drg                 = "drg-${var.name_core}-01"
    drg_attachment      = "drga-${var.name_core}-01"
    route_table_public  = "rtb-${var.name_core}-public-01"
    route_table_private = "rtb-${var.name_core}-private-01"
    nsg_bastion         = "nsg-${var.name_core}-bastion-01"
    nsg_database        = "nsg-${var.name_core}-db-01"
    subnet_public       = "sn-${var.name_core}-public-01"
    subnet_private      = "sn-${var.name_core}-private-01"
  }

  # Override wins when set - coalesce skips the null of an unset attribute
  name = { for k, v in local.default_names : k => coalesce(lookup(var.names, k, null), v) }

  anywhere     = "0.0.0.0/0"
  tcp_protocol = "6"
}

# OCI services for the Service Gateway (all services in the Oracle Services Network)
data "oci_core_services" "all" {
  filter {
    name   = "name"
    values = ["All .* Services In Oracle Services Network"]
    regex  = true
  }
}

# ------------------------------------------------------------------------------
# VCN and gateways
# ------------------------------------------------------------------------------

resource "oci_core_vcn" "hub" {
  compartment_id = var.compartment_ocid
  display_name   = local.name.vcn
  cidr_blocks    = [var.vcn_cidr]
  dns_label      = var.vcn_dns_label
  freeform_tags  = var.freeform_tags
}

resource "oci_core_internet_gateway" "hub" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.internet_gateway
  freeform_tags  = var.freeform_tags
}

resource "oci_core_nat_gateway" "hub" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.nat_gateway
  freeform_tags  = var.freeform_tags
}

resource "oci_core_service_gateway" "hub" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.service_gateway
  freeform_tags  = var.freeform_tags

  services {
    service_id = data.oci_core_services.all.services[0].id
  }
}

resource "oci_core_drg" "hub" {
  compartment_id = var.compartment_ocid
  display_name   = local.name.drg
  freeform_tags  = var.freeform_tags
}

resource "oci_core_drg_attachment" "hub" {
  drg_id        = oci_core_drg.hub.id
  display_name  = local.name.drg_attachment
  freeform_tags = var.freeform_tags

  network_details {
    id   = oci_core_vcn.hub.id
    type = "VCN"
  }
}

# ------------------------------------------------------------------------------
# Route tables - on-premises networks via the DRG
# ------------------------------------------------------------------------------

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.route_table_public
  freeform_tags  = var.freeform_tags

  route_rules {
    network_entity_id = oci_core_internet_gateway.hub.id
    destination       = local.anywhere
    destination_type  = "CIDR_BLOCK"
  }
  dynamic "route_rules" {
    for_each = var.onprem_cidrs
    content {
      network_entity_id = oci_core_drg.hub.id
      destination       = route_rules.value
      destination_type  = "CIDR_BLOCK"
    }
  }
}

resource "oci_core_route_table" "private" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.route_table_private
  freeform_tags  = var.freeform_tags

  route_rules {
    network_entity_id = oci_core_nat_gateway.hub.id
    destination       = local.anywhere
    destination_type  = "CIDR_BLOCK"
  }
  route_rules {
    network_entity_id = oci_core_service_gateway.hub.id
    destination       = data.oci_core_services.all.services[0].cidr_block
    destination_type  = "SERVICE_CIDR_BLOCK"
  }
  dynamic "route_rules" {
    for_each = var.onprem_cidrs
    content {
      network_entity_id = oci_core_drg.hub.id
      destination       = route_rules.value
      destination_type  = "CIDR_BLOCK"
    }
  }
}

# ------------------------------------------------------------------------------
# NSGs - ingress only from the on-premises networks (keyed by CIDR)
# ------------------------------------------------------------------------------

resource "oci_core_network_security_group" "bastion" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.nsg_bastion
  freeform_tags  = var.freeform_tags
}

resource "oci_core_network_security_group_security_rule" "bastion_ssh_onprem" {
  for_each                  = toset(var.onprem_cidrs)
  network_security_group_id = oci_core_network_security_group.bastion.id
  direction                 = "INGRESS"
  protocol                  = local.tcp_protocol
  description               = "SSH from on-premises network ${each.value}"
  source                    = each.value
  source_type               = "CIDR_BLOCK"
  tcp_options {
    destination_port_range {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_network_security_group_security_rule" "bastion_egress" {
  network_security_group_id = oci_core_network_security_group.bastion.id
  direction                 = "EGRESS"
  protocol                  = "all"
  description               = "Allow all outbound"
  destination               = local.anywhere
  destination_type          = "CIDR_BLOCK"
}

resource "oci_core_network_security_group" "database" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.nsg_database
  freeform_tags  = var.freeform_tags
}

resource "oci_core_network_security_group_security_rule" "db_oracle_onprem" {
  for_each                  = toset(var.onprem_cidrs)
  network_security_group_id = oci_core_network_security_group.database.id
  direction                 = "INGRESS"
  protocol                  = local.tcp_protocol
  description               = "Oracle DB from on-premises network ${each.value}"
  source                    = each.value
  source_type               = "CIDR_BLOCK"
  tcp_options {
    destination_port_range {
      min = 1521
      max = 1522
    }
  }
}

resource "oci_core_network_security_group_security_rule" "db_egress" {
  network_security_group_id = oci_core_network_security_group.database.id
  direction                 = "EGRESS"
  protocol                  = "all"
  description               = "Allow all outbound"
  destination               = local.anywhere
  destination_type          = "CIDR_BLOCK"
}

# ------------------------------------------------------------------------------
# Subnets
# ------------------------------------------------------------------------------

resource "oci_core_subnet" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.name.subnet_public
  cidr_block     = var.public_subnet_cidr
  dns_label      = var.public_subnet_dns_label
  route_table_id = oci_core_route_table.public.id
  freeform_tags  = var.freeform_tags
}

resource "oci_core_subnet" "private" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.hub.id
  display_name               = local.name.subnet_private
  cidr_block                 = var.private_subnet_cidr
  dns_label                  = var.private_subnet_dns_label
  route_table_id             = oci_core_route_table.private.id
  prohibit_public_ip_on_vnic = true
  freeform_tags              = var.freeform_tags
}

# --- EOF ----------------------------------------------------------------------
