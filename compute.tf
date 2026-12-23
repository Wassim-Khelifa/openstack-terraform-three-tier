data "openstack_images_image_v2" "ubuntu" {
  name        = var.image_name
  most_recent = true
}

resource "openstack_compute_flavor_v2" "small" {
  name      = "tier-small"
  ram       = var.instance_ram_mb
  vcpus     = 1
  disk      = 8
  is_public = true
}

resource "openstack_compute_keypair_v2" "admin" {
  name       = "three-tier-key"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "openstack_networking_port_v2" "tier" {
  for_each           = var.tiers
  name               = "${each.key}-port"
  network_id         = openstack_networking_network_v2.tier[each.key].id
  security_group_ids = [openstack_networking_secgroup_v2.tier[each.key].id]

  fixed_ip {
    subnet_id  = openstack_networking_subnet_v2.tier[each.key].id
    ip_address = var.instance_ips[each.key]
  }
}

resource "openstack_compute_instance_v2" "tier" {
  for_each  = var.tiers
  name      = "${each.key}-vm"
  image_id  = data.openstack_images_image_v2.ubuntu.id
  flavor_id = openstack_compute_flavor_v2.small.id
  key_pair  = openstack_compute_keypair_v2.admin.name
  user_data = templatefile("${path.module}/templates/${each.key}.yaml.tftpl", local.cloud_init_vars)

  network {
    port = openstack_networking_port_v2.tier[each.key].id
  }
}

resource "openstack_networking_floatingip_v2" "web" {
  pool = var.external_network
}

resource "openstack_networking_floatingip_associate_v2" "web" {
  floating_ip = openstack_networking_floatingip_v2.web.address
  port_id     = openstack_networking_port_v2.tier["web"].id
  depends_on  = [openstack_networking_router_interface_v2.tier]
}
