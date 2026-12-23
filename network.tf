data "openstack_networking_network_v2" "public" {
  name = var.external_network
}

resource "openstack_networking_network_v2" "tier" {
  for_each       = var.tiers
  name           = "${each.key}-net"
  admin_state_up = true
}

resource "openstack_networking_subnet_v2" "tier" {
  for_each        = var.tiers
  name            = "${each.key}-subnet"
  network_id      = openstack_networking_network_v2.tier[each.key].id
  cidr            = each.value
  ip_version      = 4
  dns_nameservers = var.dns_servers
}

resource "openstack_networking_router_v2" "main" {
  name                = "three-tier-router"
  external_network_id = data.openstack_networking_network_v2.public.id
}

resource "openstack_networking_router_interface_v2" "tier" {
  for_each  = openstack_networking_subnet_v2.tier
  router_id = openstack_networking_router_v2.main.id
  subnet_id = each.value.id
}
