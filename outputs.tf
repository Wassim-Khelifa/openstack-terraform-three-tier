output "subnets" {
  description = "CIDR of each tier"
  value       = { for k, s in openstack_networking_subnet_v2.tier : k => s.cidr }
}

output "router_id" {
  value = openstack_networking_router_v2.main.id
}
