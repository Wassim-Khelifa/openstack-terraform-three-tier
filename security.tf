resource "openstack_networking_secgroup_v2" "tier" {
  for_each    = var.tiers
  name        = "${each.key}-sg"
  description = "Security group for the ${each.key} tier"
}

locals {
  # Each rule: protected group, protocol, port, and allowed source (a CIDR or another group)
  sg_rules = {
    web_http    = { sg = "web", protocol = "tcp", port = 80, from_cidr = "0.0.0.0/0", from_sg = null }
    web_ssh     = { sg = "web", protocol = "tcp", port = 22, from_cidr = var.admin_cidr, from_sg = null }
    web_icmp    = { sg = "web", protocol = "icmp", port = null, from_cidr = var.admin_cidr, from_sg = null }
    app_api     = { sg = "app", protocol = "tcp", port = var.app_port, from_cidr = null, from_sg = "web" }
    app_ssh     = { sg = "app", protocol = "tcp", port = 22, from_cidr = null, from_sg = "web" }
    app_icmp    = { sg = "app", protocol = "icmp", port = null, from_cidr = null, from_sg = "web" }
    db_postgres = { sg = "db", protocol = "tcp", port = 5432, from_cidr = null, from_sg = "app" }
    db_ssh      = { sg = "db", protocol = "tcp", port = 22, from_cidr = null, from_sg = "app" }
    db_icmp     = { sg = "db", protocol = "icmp", port = null, from_cidr = null, from_sg = "app" }
  }
}

resource "openstack_networking_secgroup_rule_v2" "rule" {
  for_each          = local.sg_rules
  security_group_id = openstack_networking_secgroup_v2.tier[each.value.sg].id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = each.value.protocol
  port_range_min    = each.value.port
  port_range_max    = each.value.port
  remote_ip_prefix  = each.value.from_cidr
  remote_group_id   = each.value.from_sg == null ? null : openstack_networking_secgroup_v2.tier[each.value.from_sg].id
}
