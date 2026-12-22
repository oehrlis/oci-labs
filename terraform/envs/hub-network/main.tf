# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: main.tf
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.03.17
# Version....: 0.2.4
# Purpose....: Hub VCN with IGW, NAT-GW, SGW, DRG, route tables, NSGs and
#              public/private subnets for OraDBA Labs network stack.
# Notes......: --
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

# Hub VCN
resource "oci_core_vcn" "hub" {
  compartment_id = var.network_compartment_id
  display_name   = "vcn-${local.name}-hub-01"
  cidr_blocks    = [var.vcn_cidr]
  dns_label      = "oradba"
  freeform_tags  = local.common_tags
}

# Internet Gateway
resource "oci_core_internet_gateway" "hub" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "igw-${local.name}-hub-01"
  freeform_tags  = local.common_tags
}

# NAT Gateway
resource "oci_core_nat_gateway" "hub" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "ngw-${local.name}-hub-01"
  freeform_tags  = local.common_tags
}

# Service Gateway
resource "oci_core_service_gateway" "hub" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "sgw-${local.name}-hub-01"
  freeform_tags  = local.common_tags

  services {
    service_id = data.oci_core_services.all.services[0].id
  }
}

# Dynamic Routing Gateway
resource "oci_core_drg" "hub" {
  compartment_id = var.network_compartment_id
  display_name   = "drg-${local.name}-hub-01"
  freeform_tags  = local.common_tags
}

# DRG Attachment to VCN
resource "oci_core_drg_attachment" "hub" {
  drg_id        = oci_core_drg.hub.id
  display_name  = "drga-${local.name}-hub-01"
  freeform_tags = local.common_tags

  network_details {
    id   = oci_core_vcn.hub.id
    type = "VCN"
  }
}

# Route Table - Public
resource "oci_core_route_table" "public" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "rtb-${local.name}-hub-public-01"
  freeform_tags  = local.common_tags

  route_rules {
    network_entity_id = oci_core_internet_gateway.hub.id
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
  }
  # Routes to the on-premises networks via DRG
  dynamic "route_rules" {
    for_each = var.onprem_cidrs
    content {
      network_entity_id = oci_core_drg.hub.id
      destination       = route_rules.value
      destination_type  = "CIDR_BLOCK"
    }
  }
}

# Route Table - Private
resource "oci_core_route_table" "private" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "rtb-${local.name}-hub-private-01"
  freeform_tags  = local.common_tags

  route_rules {
    network_entity_id = oci_core_nat_gateway.hub.id
    destination       = "0.0.0.0/0"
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

# NSG - Bastion/Jumphost
resource "oci_core_network_security_group" "bastion" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "nsg-${local.name}-hub-bastion-01"
  freeform_tags  = local.common_tags
}

# NSG Rules - Bastion (SSH from on-premises networks)
resource "oci_core_network_security_group_security_rule" "bastion_ssh_onprem" {
  for_each                  = toset(var.onprem_cidrs)
  network_security_group_id = oci_core_network_security_group.bastion.id
  direction                 = "INGRESS"
  protocol                  = "6" # TCP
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
  destination               = "0.0.0.0/0"
  destination_type          = "CIDR_BLOCK"
}

# NSG - Database
resource "oci_core_network_security_group" "database" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "nsg-${local.name}-hub-db-01"
  freeform_tags  = local.common_tags
}

# NSG Rules - Database (Oracle Net from on-premises networks)
resource "oci_core_network_security_group_security_rule" "db_oracle_onprem" {
  for_each                  = toset(var.onprem_cidrs)
  network_security_group_id = oci_core_network_security_group.database.id
  direction                 = "INGRESS"
  protocol                  = "6"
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
  destination               = "0.0.0.0/0"
  destination_type          = "CIDR_BLOCK"
}

# Public Subnet
resource "oci_core_subnet" "public" {
  compartment_id = var.network_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "sn-${local.name}-hub-public-01"
  cidr_block     = var.public_subnet_cidr
  dns_label      = "public"
  route_table_id = oci_core_route_table.public.id
  freeform_tags  = local.common_tags
}

# Private Subnet
resource "oci_core_subnet" "private" {
  compartment_id             = var.network_compartment_id
  vcn_id                     = oci_core_vcn.hub.id
  display_name               = "sn-${local.name}-hub-private-01"
  cidr_block                 = var.private_subnet_cidr
  dns_label                  = "private"
  route_table_id             = oci_core_route_table.private.id
  prohibit_public_ip_on_vnic = true
  freeform_tags              = local.common_tags
}

# Data source for OCI services
data "oci_core_services" "all" {
  filter {
    name   = "name"
    values = ["All .* Services In Oracle Services Network"]
    regex  = true
  }
}
