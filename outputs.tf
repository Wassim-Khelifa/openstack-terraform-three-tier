output "subnets" {
  description = "CIDR of each tier"
  value       = { for k, s in openstack_networking_subnet_v2.tier : k => s.cidr }
}

output "router_id" {
  value = openstack_networking_router_v2.main.id
}

output "web_floating_ip" {
  description = "Public address of the web tier"
  value       = openstack_networking_floatingip_v2.web.address
}

output "private_ips" {
  value = var.instance_ips
}

output "app_url" {
  value = "http://${openstack_networking_floatingip_v2.web.address}"
}
